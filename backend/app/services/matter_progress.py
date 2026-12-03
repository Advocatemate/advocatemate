"""Live progress notifications for the matters each user follows, from each display-board poll.

Followed matters (today's daily / supplementary lists only, the lists the board calls):
* own      - listed for the user's own advocate code (APHC advocate-wise list -> AdvocateCaseLink)
* saved    - a case the user saved, listed on today's synced court list
* favourite - listed for one of the user's favourite advocates
* alert    - the user's custom alerts (their own progress notices come from custom_alerts; used here for clashes)

For own / saved / favourite matters the user is told as the board approaches the item: within 5 items, at
3, at 2, when it is next, and when the board reaches it. Each step is sent once per matter per day, and on
the device each new step replaces the last (same push tag); "Case Completed" (notifications.cases_completed)
replaces the final one. Items ahead come from custom_alerts.items_ahead - the same calculation the live
tables and custom alerts use. A "Possible Matter Clash" is sent when two followed matters in different courts
are both next or being heard at the same time. "Court has started" is sent once when the board first shows
a court with a favourite advocate's matter in session today.
"""

from __future__ import annotations

import logging
import uuid
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.db.base import as_utc, utcnow
from app.models import (
    Advocate,
    AdvocateCaseLink,
    AdvocateProfile,
    BoardItemObservation,
    Case,
    CauseList,
    CauseListItem,
    CustomAlert,
    FavouriteAdvocate,
    FavouriteCase,
)
from app.services import notifications
from app.services.board_progress import parse_current
from app.services.custom_alerts import items_ahead
from app.services.passed_over import court_date

logger = logging.getLogger(__name__)

TRACKED_PREFIXES = {"D", "S"}
_ROLE_RANK = {"own": 0, "saved": 1, "favourite": 2, "alert": 3}
COURT_STARTED_WINDOW = timedelta(minutes=10)


@dataclass
class Followed:
    court_no: str
    prefix: str
    item_no: str
    role: str
    case_id: uuid.UUID | None = None
    cases: list[str] = field(default_factory=list)
    advocates: dict[str, str] = field(default_factory=dict)  # code -> name
    label: str | None = None

    @property
    def key(self) -> tuple[str, str, str]:
        return (self.court_no, self.prefix, self.item_no)

    @property
    def case_text(self) -> str:
        return ", ".join(self.cases)

    def who(self) -> str:
        if self.role == "alert":
            return self.label or "custom alert"
        if self.advocates:
            return ", ".join(sorted(self.advocates.values()))
        return self.case_text or "your case"


def _prefix(list_type: str | None) -> str:
    return (list_type or "").strip()[:1].upper()


def followed_matters(db: Session, list_date: date) -> dict[uuid.UUID, dict[tuple, Followed]]:
    """user_id -> {(court, prefix, item): Followed}, one entry per item (the user's closest role wins)."""
    out: dict[uuid.UUID, dict[tuple, Followed]] = {}

    def add(user_id: uuid.UUID, f: Followed, case: Case | None, code: str | None, name: str | None) -> None:
        mine = out.setdefault(user_id, {})
        cur = mine.get(f.key)
        if cur is None or _ROLE_RANK[f.role] < _ROLE_RANK[cur.role]:
            if cur is not None:  # keep what the weaker entry knew
                f.cases, f.advocates = cur.cases, cur.advocates
            mine[f.key] = cur = f
        if case is not None:
            if case.canonical_key not in cur.cases:
                cur.cases.append(case.canonical_key)
            cur.case_id = cur.case_id or case.id
        if code and (f.role == "favourite" or cur.role == "favourite"):
            cur.advocates[code] = name or code

    links = [lk for lk in db.scalars(select(AdvocateCaseLink).where(AdvocateCaseLink.list_date == list_date))
             if _prefix(lk.list_type) in TRACKED_PREFIXES]
    codes = {lk.advocate_code for lk in links}
    own = {p.advocate_code: p.user_id for p in db.scalars(
        select(AdvocateProfile).where(AdvocateProfile.advocate_code.in_(codes)))} if codes else {}
    favs: dict[str, list[uuid.UUID]] = {}
    for f in (db.scalars(select(FavouriteAdvocate).where(FavouriteAdvocate.advocate_code.in_(codes)))
              if codes else []):
        favs.setdefault(f.advocate_code, []).append(f.user_id)
    names = {a.advocate_code: a.name for a in db.scalars(select(Advocate).where(Advocate.advocate_code.in_(codes)))} \
        if codes else {}
    for lk in links:
        case = db.get(Case, lk.case_id)
        p = _prefix(lk.list_type)
        if lk.advocate_code in own:
            add(own[lk.advocate_code], Followed(lk.court_no, p, lk.item_no, "own"), case, None, None)
        for user_id in favs.get(lk.advocate_code, []):
            add(user_id, Followed(lk.court_no, p, lk.item_no, "favourite"), case, lk.advocate_code,
                names.get(lk.advocate_code))

    saved = db.execute(
        select(FavouriteCase.user_id, CauseList.court_no, CauseList.list_type, CauseListItem.item_no,
               CauseListItem.case_id)
        .join(CauseListItem, CauseListItem.case_id == FavouriteCase.case_id)
        .join(CauseList, CauseList.id == CauseListItem.cause_list_id)
        .where(CauseList.list_date == list_date, CauseList.list_type.in_(TRACKED_PREFIXES))).all()
    for user_id, court_no, lt, item_no, case_id in saved:
        add(user_id, Followed(court_no, lt, item_no, "saved"), db.get(Case, case_id), None, None)

    for a in db.scalars(select(CustomAlert).where(CustomAlert.list_date == list_date)):
        add(a.user_id, Followed(a.court_no, a.list_prefix, a.item_no, "alert", label=a.label), None, None, None)
    return out


def _stage(ahead: int, reached: bool) -> str | None:
    if reached:
        return "reached"
    if ahead <= 1:
        return "next"
    if ahead == 2:
        return "ahead2"
    if ahead == 3:
        return "ahead3"
    if ahead <= 5:
        return "ahead5"
    return None


def _message(f: Followed, stage: str, ahead: int) -> tuple[str, str, str]:
    """(category, title, body) for one progress step."""
    where = f"Court {f.court_no}, Item {f.item_no}"
    case = f" ({f.case_text})" if f.case_text else ""
    items = "1 item" if ahead == 1 else f"{ahead} items"
    if f.role == "favourite":
        title = f"Advocate {f.who()}"
        body = {
            "reached": f"Your favourite advocate's case has been reached in {where}{case}. It is now being heard.",
            "next": f"{where}{case} is coming up next.",
        }.get(stage, f"{where}{case}: {items} ahead.")
        return "favourite_progress", title, body
    if stage == "reached":
        return "case_progress", "Case Reached", f"Your case{case} has been reached in {where}. It is now being heard."
    title = f"Court {f.court_no} · Item {f.item_no}"
    body = "Your case is coming up next." if stage == "next" else f"{items} ahead of your case."
    return "case_progress", title, body + (f" {f.case_text}" if f.case_text else "")


def _court_started_recently(db: Session, list_date: date, now: datetime) -> set[str]:
    """Courts whose first observed item today is within the last few minutes (the session just began)."""
    rows = db.execute(select(BoardItemObservation.court_no, func.min(BoardItemObservation.first_current_at))
                      .where(BoardItemObservation.list_date == list_date)
                      .group_by(BoardItemObservation.court_no)).all()
    return {c for c, first in rows if first and now - as_utc(first) <= COURT_STARTED_WINDOW}


def check_board(db: Session, rows, observed_at: datetime | None = None) -> int:
    """Notify followed matters from one display-board snapshot. Returns notifications recorded."""
    now = as_utc(observed_at or utcnow())
    d = court_date(now)
    board: dict[str, tuple[str, str] | None] = {}
    for row in rows:
        get = (lambda k, r=row: r.get(k)) if isinstance(row, dict) else (lambda k, r=row: getattr(r, k))
        if get("state") == "in_progress":
            board[str(get("court_no"))] = parse_current(get("current_item"))
    if not board:
        return 0
    started = _court_started_recently(db, d, now)
    sent = 0
    for user_id, matters in followed_matters(db, d).items():
        near: list[tuple[Followed, str]] = []
        for f in matters.values():
            if f.court_no not in board:
                continue
            current = board[f.court_no]
            ahead = items_ahead(current, f.prefix, f.item_no)
            if ahead is None:
                continue
            reached = current == (f.prefix, f.item_no)
            now_text = f"{current[0]}-{current[1]}" if current else ""
            if reached or ahead <= 1:
                near.append((f, now_text))
            if f.role == "alert":
                continue  # custom alerts send their own progress notices
            deep = f"advocatemate://cases/{f.case_id}" if f.case_id else "advocatemate://live"
            data = {"court_no": f.court_no, "item_no": f.item_no, "list_prefix": f.prefix, "role": f.role,
                    "items_ahead": ahead, "board_now": now_text, "cases": f.cases,
                    "case_id": str(f.case_id) if f.case_id else None,
                    "advocates": [{"code": c, "name": n} for c, n in sorted(f.advocates.items())]}
            tag = notifications.matter_tag(d, f.court_no, f.prefix, f.item_no)
            if f.role == "favourite" and f.court_no in started and ahead > 5:
                case = f" ({f.case_text})" if f.case_text else ""
                if notifications.notify(
                    db, user_id, category="favourite_progress", title=f"Advocate {f.who()}",
                    body=f"Court {f.court_no} has started (now at {now_text}). Item {f.item_no}{case} is listed, "
                         f"{ahead} items ahead.",
                    dedupe_key=f"court-started:{d.isoformat()}:{f.court_no}", deep_link="advocatemate://live",
                    data={**data, "stage": "court_started"}, push_tag=tag,
                ):
                    sent += 1
            stage = _stage(ahead, reached)
            if stage is None:
                continue
            category, title, body = _message(f, stage, ahead)
            if notifications.notify(
                db, user_id, category=category, title=title, body=body,
                dedupe_key=f"progress:{d.isoformat()}:{f.court_no}:{f.prefix}-{f.item_no}:{stage}",
                deep_link=deep, data={**data, "stage": stage}, push_tag=tag,
            ):
                sent += 1
        # Possible clash: two followed matters in different courts both next / being heard right now.
        near.sort(key=lambda x: (x[0].court_no, x[0].item_no))
        for i, (a, a_now) in enumerate(near):
            for b, b_now in near[i + 1:]:
                if a.court_no == b.court_no:
                    continue
                body = (f"Court {a.court_no} Item {a.item_no} ({a.who()}) - board at {a_now}; "
                        f"Court {b.court_no} Item {b.item_no} ({b.who()}) - board at {b_now}. "
                        "Both are next or being heard now.")
                pair = sorted([f"{a.court_no}:{a.prefix}-{a.item_no}", f"{b.court_no}:{b.prefix}-{b.item_no}"])
                if notifications.notify(
                    db, user_id, category="matter_clash", title="Possible Matter Clash", body=body,
                    dedupe_key=f"clash:{d.isoformat()}:{pair[0]}:{pair[1]}", deep_link="advocatemate://live",
                    data={"matters": pair, "board": {a.court_no: a_now, b.court_no: b_now}},
                    push_tag=f"clash:{d.isoformat()}",
                ):
                    sent += 1
    return sent
