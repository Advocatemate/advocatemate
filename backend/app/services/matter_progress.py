"""Live progress notifications for the matters each user follows, from each display-board poll.

Followed matters (today's daily / supplementary lists only, the lists the board calls):
* own       - listed for the user's own advocate code (APHC advocate-wise list -> AdvocateCaseLink)
* favourite - listed for one of the user's favourite advocates
* saved     - a case the user saved, listed on today's synced court list
* alert     - the user's custom alerts (their own progress notices come from custom_alerts; used here for
              session-started notices and clashes)

A matter is one advocate's (or one saved case's) entry at one court, list and *main* item: sub-items
(78.1, 78.2) belong to their main item (78), so progress is counted and reported on the main item and a
sub-item never gets a notification of its own. Two advocates listed on the same item are two matters:
each is notified on its own, so neither is skipped because the other shares its item number.

Steps (each sent once per matter per day): 10, 5, 3 and 2 items ahead, then when the board reaches the
item. When the board jumps past a step, the closest step is sent with the real distance (progress_steps).
If the board goes past an item without showing it, a "was passed" notice is sent (board_progress.PassedItems).
Every notice names the advocate: the one followed, or for a saved case the counsel printed in the court's list.
On the device each new step replaces the last (same push tag);
"Case Completed" (notifications.cases_completed) replaces the final one. "Session started" is sent once
per court per day to every user following a matter in that court, when the board first shows the court
in session. A "Possible Matter Clash" is sent when two followed matters in different courts are both within 5
items, and again as the farther one comes to 4, 3, 2 and then 1 or none ahead: up to five notices per clash.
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
from app.services.board_progress import PassedItems, parse_current
from app.services.passed_over import court_date
from app.services.progress_steps import distance_text, main_item, main_items_ahead, names_text, stage_for

logger = logging.getLogger(__name__)

TRACKED_PREFIXES = {"D", "S"}
_ROLE_RANK = {"own": 0, "favourite": 1, "saved": 2, "alert": 3}
CLASH_WITHIN = 5  # items ahead
COURT_STARTED_WINDOW = timedelta(minutes=10)


@dataclass
class Followed:
    court_no: str
    prefix: str
    item_no: str  # the main item
    role: str
    identity: str  # whose matter: "adv:<code>", "case:<uuid>" or "alert:<uuid>"
    case_id: uuid.UUID | None = None
    cases: list[str] = field(default_factory=list)
    case_ids: list[uuid.UUID] = field(default_factory=list)
    items: list[str] = field(default_factory=list)  # exact items listed (78, 78.1)
    advocates: dict[str, str] = field(default_factory=dict)  # code -> name
    label: str | None = None
    counsel: list[str] = field(default_factory=list)  # saved case: advocates printed in the court's list

    @property
    def key(self) -> tuple[str, str, str, str]:
        return (self.court_no, self.prefix, self.item_no, self.identity)

    @property
    def case_text(self) -> str:
        return ", ".join(self.cases)

    def advocate_text(self) -> str:
        return names_text(sorted(self.advocates.values()) or self.counsel)

    def who(self) -> str:
        if self.role == "alert":
            return self.label or "custom alert"
        if self.advocates:
            return ", ".join(sorted(self.advocates.values()))
        return self.case_text or "your case"


def _prefix(list_type: str | None) -> str:
    return (list_type or "").strip()[:1].upper()


def followed_matters(db: Session, list_date: date) -> dict[uuid.UUID, dict[tuple, Followed]]:
    """user_id -> {(court, prefix, main item, identity): Followed}: one entry per matter."""
    out: dict[uuid.UUID, dict[tuple, Followed]] = {}

    def add(user_id: uuid.UUID, f: Followed, item_no: str, case: Case | None) -> None:
        mine = out.setdefault(user_id, {})
        cur = mine.get(f.key)
        if cur is None:
            mine[f.key] = cur = f
        elif _ROLE_RANK[f.role] < _ROLE_RANK[cur.role]:  # own beats favourite for the same advocate
            cur.role = f.role
        cur.advocates.update(f.advocates)
        if item_no not in cur.items:
            cur.items.append(item_no)
        if case is not None and case.id not in cur.case_ids:
            cur.case_ids.append(case.id)
            cur.cases.append(case.canonical_key)
            cur.case_id = cur.case_id or case.id

    links = [lk for lk in db.scalars(select(AdvocateCaseLink).where(AdvocateCaseLink.list_date == list_date))
             if _prefix(lk.list_type) in TRACKED_PREFIXES]
    codes = {lk.advocate_code for lk in links}
    own: dict[str, list[uuid.UUID]] = {}
    for p in (db.scalars(select(AdvocateProfile).where(AdvocateProfile.advocate_code.in_(codes))) if codes else []):
        own.setdefault(p.advocate_code, []).append(p.user_id)
    favs: dict[str, list[uuid.UUID]] = {}
    for f in (db.scalars(select(FavouriteAdvocate).where(FavouriteAdvocate.advocate_code.in_(codes)))
              if codes else []):
        favs.setdefault(f.advocate_code, []).append(f.user_id)
    names = {a.advocate_code: a.name for a in db.scalars(select(Advocate).where(Advocate.advocate_code.in_(codes)))} \
        if codes else {}
    for lk in links:
        case = db.get(Case, lk.case_id)
        p, main = _prefix(lk.list_type), main_item(lk.item_no)
        who = {lk.advocate_code: names.get(lk.advocate_code) or lk.advocate_code}
        for user_id in own.get(lk.advocate_code, []):
            add(user_id, Followed(lk.court_no, p, main, "own", f"adv:{lk.advocate_code}", advocates=dict(who)),
                lk.item_no, case)
        for user_id in favs.get(lk.advocate_code, []):
            add(user_id, Followed(lk.court_no, p, main, "favourite", f"adv:{lk.advocate_code}",
                                  advocates=dict(who)), lk.item_no, case)

    saved = db.execute(
        select(FavouriteCase.user_id, CauseList.court_no, CauseList.list_type, CauseListItem.item_no,
               CauseListItem.case_id, CauseListItem.petitioner_advocates, CauseListItem.respondent_advocates)
        .join(CauseListItem, CauseListItem.case_id == FavouriteCase.case_id)
        .join(CauseList, CauseList.id == CauseListItem.cause_list_id)
        .where(CauseList.list_date == list_date, CauseList.list_type.in_(TRACKED_PREFIXES))).all()
    for user_id, court_no, lt, item_no, case_id, pet, res in saved:
        main = main_item(item_no)
        # A saved case already followed through one of the user's advocates is the same matter: no second notice.
        if any(f.court_no == court_no and f.prefix == lt and f.item_no == main and case_id in f.case_ids
               for f in out.get(user_id, {}).values()):
            continue
        add(user_id, Followed(court_no, lt, main, "saved", f"case:{case_id}",
                              counsel=[*(pet or []), *(res or [])]), item_no, db.get(Case, case_id))

    for a in db.scalars(select(CustomAlert).where(CustomAlert.list_date == list_date)):
        add(a.user_id, Followed(a.court_no, a.list_prefix, main_item(a.item_no), "alert", f"alert:{a.id}",
                                label=a.label), a.item_no, None)
    return out


def _message(f: Followed, stage: str, ahead: int | None, passed: str = "") -> tuple[str, str, str]:
    """(category, title, body) for one progress step. Always the main item: "Item 78", never "78.1"."""
    where = f"Court {f.court_no}, Item {f.item_no}"
    case = f" ({f.case_text})" if f.case_text else ""
    name = f.advocate_text()
    title = f"Advocate {name}" if name else f"Court {f.court_no} · Item {f.item_no}"
    if stage == "passed":
        return ("favourite_progress" if f.role == "favourite" else "case_progress"), title, f"{where}{case} {passed}"
    if f.role == "favourite":
        if stage == "reached":
            body = f"Your favourite advocate's case has been reached in {where}{case}. It is now being heard."
        else:
            body = f"{where}{case}: {distance_text(ahead)}."
        return "favourite_progress", title, body
    if stage == "reached":
        by = f"Advocate {name}: your" if name else "Your"
        return "case_progress", "Case Reached", f"{by} case{case} has been reached in {where}. It is now being heard."
    return "case_progress", title, f"{where}{case}: {distance_text(ahead)}."


def _clash_label(f: Followed, now_text: str, ahead: int) -> str:
    case = f", {f.case_text}" if f.case_text and f.role != "alert" else ""
    away = f", {ahead} items ahead" if ahead > 1 else ""
    return f"Court {f.court_no} Item {f.item_no} ({f.who()}{case}) - board at {now_text}{away}"


def _first_seen_today(db: Session, list_date: date) -> dict[str, datetime]:
    """Court -> when the board first showed it calling an item today."""
    rows = db.execute(select(BoardItemObservation.court_no, func.min(BoardItemObservation.first_current_at))
                      .where(BoardItemObservation.list_date == list_date)
                      .group_by(BoardItemObservation.court_no)).all()
    return {c: as_utc(first) for c, first in rows if first}


def _sessions_started(db: Session, rows, list_date: date, now: datetime) -> dict[str, str]:
    """Courts whose session has just started -> what the board shows ("D-0" / "D-1"): the board shows the
    session-started marker, or the court's first called item today is within the last few minutes."""
    first = _first_seen_today(db, list_date)
    out: dict[str, str] = {}
    for row in rows:
        get = (lambda k, r=row: r.get(k)) if isinstance(row, dict) else (lambda k, r=row: getattr(r, k))
        court, state = str(get("court_no")), get("state")
        if state == "session_started":
            out[court] = "D-0"
        elif state == "in_progress" and court in first and now - first[court] <= COURT_STARTED_WINDOW:
            out[court] = get("current_item") or ""
    return out


def _tag(d: date, f: Followed, primary: dict[tuple, str]) -> str:
    """One push tag per matter. The user's first matter at an item keeps the plain item tag (so "Case
    Completed" replaces it); another advocate's matter at the same item gets its own tag, so neither hides
    the other on the device."""
    base = notifications.matter_tag(d, f.court_no, f.prefix, f.item_no)
    return base if primary.get((f.court_no, f.prefix, f.item_no)) == f.identity else f"{base}:{f.identity}"


def check_board(db: Session, rows, observed_at: datetime | None = None) -> int:
    """Notify followed matters from one display-board snapshot. Returns notifications recorded."""
    now = as_utc(observed_at or utcnow())
    d = court_date(now)
    board: dict[str, tuple[str, str] | None] = {}
    for row in rows:
        get = (lambda k, r=row: r.get(k)) if isinstance(row, dict) else (lambda k, r=row: getattr(r, k))
        if get("state") == "in_progress":
            board[str(get("court_no"))] = parse_current(get("current_item"))
    started = _sessions_started(db, rows, d, now)
    if not board and not started:
        return 0
    passed_items = PassedItems(db, rows, d, now)
    sent = 0
    for user_id, matters in followed_matters(db, d).items():
        ordered = sorted(matters.values(), key=lambda f: (_ROLE_RANK[f.role], f.identity))
        primary: dict[tuple, str] = {}
        for f in ordered:
            primary.setdefault((f.court_no, f.prefix, f.item_no), f.identity)

        # Session started: once per court per day, naming every matter the user follows there.
        for court, now_text in sorted(started.items()):
            here = [f for f in ordered if f.court_no == court]
            if not here:
                continue
            listed = "; ".join(f"Item {f.item_no} ({f.who()})" for f in sorted(here, key=lambda f: int(f.item_no)
                                                                                   if f.item_no.isdigit() else 0))
            shown = f" Board at {now_text}." if now_text and now_text != "D-0" else ""
            if notifications.notify(
                db, user_id, category="favourite_progress" if all(f.role == "favourite" for f in here)
                else "case_progress",
                title=f"Court {court} · Session started",
                body=f"Court {court} session has started.{shown} Your tracked matters: {listed}.",
                dedupe_key=f"session-started:{d.isoformat()}:{court}", deep_link="advocatemate://live",
                data={"court_no": court, "stage": "session_started", "board_now": now_text,
                      "matters": [{"item_no": f.item_no, "identity": f.identity, "cases": f.cases} for f in here]},
                push_tag=f"session:{d.isoformat()}:{court}",
            ):
                sent += 1

        near: list[tuple[Followed, str, int]] = []
        for f in ordered:
            if f.court_no not in board:
                continue
            current = board[f.court_no]
            ahead = main_items_ahead(current, f.prefix, f.item_no)
            passed = None
            if ahead is None:
                passed = passed_items.text(f.court_no, f.prefix, f.item_no) if f.role != "alert" else None
                if passed is None:
                    continue
            reached = ahead == 0 and current is not None and main_item(current[1]) == f.item_no
            now_text = f"{current[0]}-{current[1]}" if current else ""
            if ahead is not None and ahead <= CLASH_WITHIN:
                near.append((f, now_text, ahead))
            if f.role == "alert":
                continue  # custom alerts send their own progress notices
            stage = "passed" if ahead is None else stage_for(ahead, reached)
            if stage is None:
                continue
            category, title, body = _message(f, stage, ahead, passed or "")
            deep = f"advocatemate://cases/{f.case_id}" if f.case_id else "advocatemate://live"
            data = {"court_no": f.court_no, "item_no": f.item_no, "items": f.items, "list_prefix": f.prefix,
                    "role": f.role, "identity": f.identity, "items_ahead": ahead, "board_now": now_text,
                    "cases": f.cases, "case_id": str(f.case_id) if f.case_id else None, "stage": stage,
                    "advocates": [{"code": c, "name": n} for c, n in sorted(f.advocates.items())]}
            if notifications.notify(
                db, user_id, category=category, title=title, body=body,
                dedupe_key=f"progress:{d.isoformat()}:{f.identity}:{f.court_no}:{f.prefix}-{f.item_no}:{stage}",
                deep_link=deep, data=data, push_tag=_tag(d, f, primary),
            ):
                sent += 1

        # Possible clash: two followed matters in different courts both close now. Every matter counts (two
        # advocates at one item are two matters), identified by advocate and case.
        near.sort(key=lambda x: (x[0].court_no, x[0].item_no, x[0].identity))
        for i, (a, a_now, a_ahead) in enumerate(near):
            for b, b_now, b_ahead in near[i + 1:]:
                if a.court_no == b.court_no:
                    continue
                # Both are at least this close; one notice for each of 5, 4, 3, 2 and 1-or-none.
                step = max(a_ahead, b_ahead, 1)
                body = f"{_clash_label(a, a_now, a_ahead)}; {_clash_label(b, b_now, b_ahead)}. " + (
                    "Both are next or being heard now." if step == 1 else f"Both are within {step} items.")
                pair = sorted([f"{a.court_no}:{a.prefix}-{a.item_no}:{a.identity}",
                               f"{b.court_no}:{b.prefix}-{b.item_no}:{b.identity}"])
                if notifications.notify(
                    db, user_id, category="matter_clash", title="Possible Matter Clash", body=body,
                    dedupe_key=f"clash:{d.isoformat()}:{step}:{pair[0]}:{pair[1]}", deep_link="advocatemate://live",
                    data={"matters": pair, "within": step, "board": {a.court_no: a_now, b.court_no: b_now}},
                    # each step replaces the same clash's last one; another clash keeps its own notification
                    push_tag=f"clash:{d.isoformat()}:{pair[0]}:{pair[1]}",
                ):
                    sent += 1
    return sent
