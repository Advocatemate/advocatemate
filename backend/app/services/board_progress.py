"""What the display board shows a court doing: which items it has completed, and how fast it moves.

Each display-board poll records the item every court in session shows as current
(:class:`BoardItemObservation`). From those observations:

* **Completion** - an item is completed only when the board itself shows the court has moved on: the
  item was the court's current item, the board then showed another item for that court on two
  consecutive polls, and the item was not listed as kept back / pending at either of those polls.
  An item that just disappears (court not in session, board unavailable) is never treated as completed.
* **Pace** - minutes per item from the times the board moved forward between items today, used for the
  live ETA. No pace is reported until the board has shown enough forward movement.
"""

from __future__ import annotations

import logging
import re
from dataclasses import dataclass
from datetime import date, datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.base import as_utc, utcnow
from app.models import BoardItemObservation
from app.services.passed_over import court_date, parse_item_numbers

logger = logging.getLogger(__name__)

POLLS_TO_CONFIRM = 2
_CURRENT_RE = re.compile(r"^([A-Za-z])-(\d{1,4}(?:\.\d{1,3})?)$")
_MAX_GAP = timedelta(minutes=45)  # longer gaps (lunch, a break) are not part of the court's pace
_PACE_TRANSITIONS = 10
_MIN_ITEMS_FOR_PACE = 2
_PASSED_WINDOW = timedelta(minutes=10)  # an older jump is not news (a matter followed later, a restart)


@dataclass(frozen=True)
class CompletedItem:
    list_date: date
    court_no: str
    list_prefix: str
    item_no: str


def parse_current(text: str | None) -> tuple[str, str] | None:
    """'D-24.1' -> ('D', '24.1'); None for anything else."""
    m = _CURRENT_RE.match((text or "").strip())
    return (m.group(1).upper(), m.group(2)) if m else None


def _num(item_no: str) -> float | None:
    try:
        return float(item_no)
    except ValueError:
        return None


def _field(row, name: str):
    return row.get(name) if isinstance(row, dict) else getattr(row, name)


def record_board(db: Session, rows, observed_at: datetime | None = None) -> list[CompletedItem]:
    """Record one display-board snapshot; returns the items newly confirmed as completed."""
    now = as_utc(observed_at or utcnow())
    list_date = court_date(now)
    completed: list[CompletedItem] = []
    for row in rows:
        if _field(row, "state") != "in_progress":
            continue
        current = parse_current(_field(row, "current_item"))
        if current is None:
            continue
        court_no = str(_field(row, "court_no"))
        prefix, item_no = current
        shown = parse_item_numbers(_field(row, "kept_back")) or []
        pending = parse_item_numbers(",".join(_field(row, "pending_serials") or [])) or []
        kept = set(shown) | set(pending)

        observations = {
            (o.list_prefix, o.item_no): o
            for o in db.scalars(select(BoardItemObservation).where(
                BoardItemObservation.list_date == list_date, BoardItemObservation.court_no == court_no))
        }
        cur = observations.get((prefix, item_no))
        if cur is None:
            cur = BoardItemObservation(list_date=list_date, court_no=court_no, list_prefix=prefix, item_no=item_no,
                                       first_current_at=now, last_current_at=now, polls_after_left=0)
            db.add(cur)
        else:
            cur.last_current_at = now
            cur.left_at, cur.polls_after_left = None, 0
            if cur.outcome == "kept_back":  # called again after being kept back
                cur.outcome, cur.outcome_at = None, None

        for key, o in observations.items():
            if key == (prefix, item_no) or o.outcome is not None:
                continue
            # Kept-back numbers on the board refer to the list the court is on now.
            if o.list_prefix == prefix and o.item_no in kept:
                o.outcome, o.outcome_at = "kept_back", now
                o.left_at = o.left_at or now
                continue
            if o.left_at is None:
                o.left_at, o.polls_after_left = now, 1
            elif as_utc(o.left_at) < now:
                o.polls_after_left += 1
            if o.polls_after_left >= POLLS_TO_CONFIRM:
                o.outcome, o.outcome_at = "completed", now
                completed.append(CompletedItem(list_date, court_no, o.list_prefix, o.item_no))
    db.flush()
    return completed


class PassedItems:
    """Items the board went past without ever showing them, for one poll (each court's record is read once)."""

    def __init__(self, db: Session, rows, list_date: date, now: datetime | None = None):
        self._db, self._date, self._now = db, list_date, as_utc(now or utcnow())
        self._rows = {str(_field(r, "court_no")): r for r in rows}
        self._seen: dict[str, list[BoardItemObservation]] = {}

    def text(self, court_no: str, prefix: str, item_no: str) -> str | None:
        """What to tell the user when the board has just gone past this main item without showing it, else None.

        Sent only once a later item has been seen on two polls (or two later items), so one wrong reading
        never counts, and only within a few minutes of the jump."""
        row = self._rows.get(court_no)
        current = parse_current(_field(row, "current_item")) if row and _field(row, "state") == "in_progress" else None
        if current is None or current[0] != prefix or not item_no.isdigit():
            return None
        target, at = int(item_no), int(float(current[1]))
        if at <= target:
            return None
        if court_no not in self._seen:
            self._seen[court_no] = list(self._db.scalars(select(BoardItemObservation).where(
                BoardItemObservation.list_date == self._date, BoardItemObservation.court_no == court_no)))
        shown = [(int(float(o.item_no)), o) for o in self._seen[court_no] if o.list_prefix == prefix]
        later = [o for n, o in shown if n > target]
        if not later or any(n == target for n, _ in shown):
            return None
        if self._now - min(as_utc(o.first_current_at) for o in later) > _PASSED_WINDOW:
            return None
        if len(later) < 2 and as_utc(later[0].last_current_at) <= as_utc(later[0].first_current_at):
            return None
        kept = [*(parse_item_numbers(_field(row, "kept_back")) or []),
                *(parse_item_numbers(",".join(_field(row, "pending_serials") or [])) or [])]
        return f"was passed. The board is now at Item {at} and did not show Item {item_no}. " + (
            "The court has kept it back." if any(k.split(".")[0] == item_no for k in kept)
            else "It may be called later; please check with the court.")


def court_paces(db: Session, list_date: date | None = None) -> dict[str, float]:
    """court_no -> observed minutes per item today (only courts with enough forward movement)."""
    list_date = list_date or court_date()
    by_court: dict[str, list[BoardItemObservation]] = {}
    for o in db.scalars(select(BoardItemObservation).where(BoardItemObservation.list_date == list_date)):
        by_court.setdefault(o.court_no, []).append(o)
    out: dict[str, float] = {}
    for court_no, obs in by_court.items():
        obs.sort(key=lambda o: as_utc(o.first_current_at))
        steps: list[tuple[float, float]] = []  # (minutes, items advanced)
        for a, b in zip(obs, obs[1:], strict=False):
            na, nb = _num(a.item_no), _num(b.item_no)
            if a.list_prefix != b.list_prefix or na is None or nb is None:
                continue
            advanced = int(nb) - int(na)
            gap = as_utc(b.first_current_at) - as_utc(a.first_current_at)
            if advanced <= 0 or gap > _MAX_GAP:
                continue
            steps.append((gap.total_seconds() / 60, float(advanced)))
        steps = steps[-_PACE_TRANSITIONS:]
        items = sum(s[1] for s in steps)
        if items >= _MIN_ITEMS_FOR_PACE:
            out[court_no] = round(sum(s[0] for s in steps) / items, 2)
    return out


def completed_items(db: Session, list_date: date | None = None) -> dict[str, list[str]]:
    """court_no -> items the board confirmed as completed today, as the board writes them ("D-29")."""
    list_date = list_date or court_date()
    out: dict[str, list[str]] = {}
    for o in db.scalars(select(BoardItemObservation).where(BoardItemObservation.list_date == list_date,
                                                           BoardItemObservation.outcome == "completed")
                        .order_by(BoardItemObservation.outcome_at)):
        out.setdefault(o.court_no, []).append(f"{o.list_prefix}-{o.item_no}")
    return out
