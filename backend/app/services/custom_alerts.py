"""Custom alerts: a user watches one court item for a hearing date and is told as the board approaches it.

Notifications come only from what the APHC display board shows for that court (the backend's poll), with
the same steps as every tracked matter (progress_steps): 10, 5, 3 and 2 items ahead, then when the board
reaches the item. Each notice names the advocate(s) on the item. Sub-items are counted and reported
with their main item (an alert on 75.1 says "Item 75").

Each alert carries the case(s) listed at its court and item on that date (from the synced court cause list,
or the advocate-wise list when the court list has not been synced), so the app can show what it is for.
"""

from __future__ import annotations

import logging
import re
import uuid
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.errors import AppError, Conflict, NotFound
from app.models import (
    Advocate,
    AdvocateCaseLink,
    AdvocateProfile,
    Case,
    CauseList,
    CustomAlert,
    FavouriteAdvocate,
    Notification,
    PublicationStatus,
)
from app.services import notifications
from app.services.board_progress import PassedItems, parse_current
from app.services.passed_over import court_date
from app.services.progress_steps import distance_text, main_item, main_items_ahead, names_text, stage_for

logger = logging.getLogger(__name__)
MAX_PER_DATE = 50
MAX_DAYS_AHEAD = 30
_ITEM_RE = re.compile(r"^(?:([DdSs])\s*-\s*)?(\d{1,4}(?:\.\d{1,3})?)$")


def parse_item(text: str) -> tuple[str, str]:
    """'36' -> ('D', '36'); 'S-3' -> ('S', '3'). Items without a prefix are daily-list items."""
    m = _ITEM_RE.match((text or "").strip())
    if not m:
        raise AppError("Enter the item number exactly as the board or cause list shows it, e.g. 36 or 24.1.",
                       code="invalid_item_no", status_code=422)
    prefix, item = (m.group(1) or "D").upper(), m.group(2)
    if "." in item:
        main, sub = item.split(".")
        item = f"{int(main)}.{int(sub)}"
    else:
        item = str(int(item))
    if item.split(".")[0] == "0":
        raise AppError("Item numbers start at 1.", code="invalid_item_no", status_code=422)
    return prefix, item


def serialize(a: CustomAlert) -> dict:
    return {"id": str(a.id), "list_date": a.list_date, "court_no": a.court_no, "list_prefix": a.list_prefix,
            "item_no": a.item_no, "label": a.label, "created_at": a.created_at}


def _on_item(item_no: str, alert_item: str) -> bool:
    """An alert on a main item (75) covers its sub-items (75.1); one on a sub-item only that sub-item."""
    return item_no == alert_item or ("." not in alert_item and item_no.split(".")[0] == alert_item)


def alert_details(db: Session, a: CustomAlert, *, fetch: bool = False) -> dict:
    """The alert with the case(s) listed at its court and item, the advocates on them and the bench.

    Cases come from the synced court cause list for that list and date; when it has not been synced (and
    ``fetch`` is set) it is fetched once; failing that, from the advocate-wise lists already stored.
    """
    out = serialize(a)
    cl = db.scalar(select(CauseList).where(CauseList.list_type == a.list_prefix, CauseList.list_date == a.list_date,
                                           CauseList.court_no == a.court_no))
    if cl is None and fetch:
        from app.services import cause_lists

        try:
            with db.begin_nested():
                cause_lists.get_court_listing(db, a.list_prefix, a.list_date, a.court_no)
        except Exception:  # noqa: BLE001 - details are best effort; the alert itself still works
            logger.info("custom alert details: court list %s/%s not available", a.court_no, a.list_date)
        cl = db.scalar(select(CauseList).where(CauseList.list_type == a.list_prefix,
                                               CauseList.list_date == a.list_date, CauseList.court_no == a.court_no))
    links = [lk for lk in db.scalars(select(AdvocateCaseLink).where(
        AdvocateCaseLink.list_date == a.list_date, AdvocateCaseLink.court_no == a.court_no))
        if (lk.list_type or "D").strip()[:1].upper() == a.list_prefix and _on_item(lk.item_no, a.item_no)]
    names = {adv.advocate_code: adv.name for adv in db.scalars(
        select(Advocate).where(Advocate.advocate_code.in_({lk.advocate_code for lk in links})))} if links else {}
    tracked: dict = {}
    for lk in links:
        tracked.setdefault(lk.case_id, []).append(names.get(lk.advocate_code) or lk.advocate_code)

    cases: list[dict] = []
    if cl is not None:
        for it in sorted(cl.items, key=lambda i: i.sequence):
            if not _on_item(it.item_no, a.item_no):
                continue
            cases.append({
                "item_no": it.item_no, "case_id": str(it.case_id) if it.case_id else None,
                "case_number": it.case_display, "petitioner": it.petitioner, "respondent": it.respondent,
                "petitioner_advocates": it.petitioner_advocates or [],
                "respondent_advocates": it.respondent_advocates or [], "stage": it.stage, "district": it.district,
                "tracked_advocates": sorted(set(tracked.get(it.case_id, []))),
            })
    if not cases:
        for case_id, advs in tracked.items():
            case = db.get(Case, case_id)
            item = next(lk.item_no for lk in links if lk.case_id == case_id)
            cases.append({
                "item_no": item, "case_id": str(case_id), "case_number": case.canonical_key if case else None,
                "petitioner": None, "respondent": None, "petitioner_advocates": [], "respondent_advocates": [],
                "stage": None, "district": None, "tracked_advocates": sorted(set(advs)),
            })
    bench = cl.bench if cl is not None and cl.bench else db.scalar(
        select(PublicationStatus.coram).where(PublicationStatus.list_date == a.list_date,
                                              PublicationStatus.court_no == a.court_no).limit(1))
    out.update(cases=cases, bench=bench, cause_list_synced=cl is not None)
    return out


def list_alerts(db: Session, user_id: uuid.UUID, list_date: date | None = None) -> list[dict]:
    d = list_date or court_date()
    rows = db.scalars(select(CustomAlert).where(CustomAlert.user_id == user_id, CustomAlert.list_date == d)
                      .order_by(CustomAlert.created_at))
    return [alert_details(db, a, fetch=True) for a in rows]


def create(db: Session, user_id: uuid.UUID, *, court_no: str, item_no: str, label: str | None,
           list_date: date | None) -> dict:
    today = court_date()
    d = list_date or today
    if d < today or d > today + timedelta(days=MAX_DAYS_AHEAD):
        raise AppError("Alerts can be set for today or a coming hearing date.", code="invalid_alert_date",
                       status_code=422)
    prefix, item = parse_item(item_no)
    court = str(int(court_no))
    count = db.scalar(select(func.count()).select_from(CustomAlert)
                      .where(CustomAlert.user_id == user_id, CustomAlert.list_date == d))
    if count >= MAX_PER_DATE:
        raise AppError(f"You can set up to {MAX_PER_DATE} alerts for one date.", code="too_many_alerts",
                       status_code=422)
    a = CustomAlert(user_id=user_id, list_date=d, court_no=court, list_prefix=prefix, item_no=item,
                    label=(label or "").strip() or None)
    try:
        with db.begin_nested():
            db.add(a)
            db.flush()
    except IntegrityError as e:
        raise Conflict("You already have an alert for this court and item.", code="alert_exists") from e
    return alert_details(db, a)


def delete(db: Session, user_id: uuid.UUID, alert_id: uuid.UUID) -> None:
    a = db.get(CustomAlert, alert_id)
    if a is None or a.user_id != user_id:
        raise NotFound("Alert not found")
    db.delete(a)


def items_ahead(current: tuple[str, str] | None, prefix: str, item_no: str) -> int | None:
    """Items between the board's current item and this one: 0 when reached or a sub-item of the current
    item, None when unknown (other list / not in session) or already passed."""
    if current is None or current[0] != prefix:
        return None
    try:
        now = [int(x) for x in (current[1].split(".") + ["0"])[:2]]
        tgt = [int(x) for x in (item_no.split(".") + ["0"])[:2]]
    except ValueError:
        return None
    if tgt == now:
        return 0
    if tgt[0] > now[0]:
        return tgt[0] - now[0] - 1
    if tgt[0] == now[0] and tgt[1] > now[1]:
        return 0
    return None


def _advocate_names(db: Session, a: CustomAlert) -> str:
    """Whose matter the alert is for: the user's own or favourite advocates listed on the item, else the
    advocates printed on it in the court's list; "" when neither is known yet."""
    main = main_item(a.item_no)
    followed = db.execute(
        select(AdvocateCaseLink.item_no, AdvocateCaseLink.list_type, Advocate.name)
        .join(Advocate, Advocate.advocate_code == AdvocateCaseLink.advocate_code)
        .where(AdvocateCaseLink.list_date == a.list_date, AdvocateCaseLink.court_no == a.court_no,
               AdvocateCaseLink.advocate_code.in_(
                   select(AdvocateProfile.advocate_code).where(AdvocateProfile.user_id == a.user_id).union(
                       select(FavouriteAdvocate.advocate_code).where(FavouriteAdvocate.user_id == a.user_id))))).all()
    names = sorted({name for item, lt, name in followed if name and main_item(item) == main
                    and (lt or "D").strip()[:1].upper() == a.list_prefix})
    if not names:
        names = [n for c in alert_details(db, a)["cases"]
                 for n in (*c["petitioner_advocates"], *c["respondent_advocates"], *c["tracked_advocates"])]
    return names_text(names)


def check_board(db: Session, rows, list_date: date | None = None) -> int:
    """Notify custom alerts from one display-board snapshot. Returns notifications recorded."""
    d = list_date or court_date()
    alerts = list(db.scalars(select(CustomAlert).where(CustomAlert.list_date == d)))
    if not alerts:
        return 0
    board = {}
    for row in rows:
        get = (lambda k, r=row: r.get(k)) if isinstance(row, dict) else (lambda k, r=row: getattr(r, k))
        if get("state") == "in_progress":
            board[str(get("court_no"))] = parse_current(get("current_item"))
    passed_items = PassedItems(db, rows, d)
    sent = 0
    for a in alerts:
        current = board.get(a.court_no)
        main = main_item(a.item_no)
        ahead = main_items_ahead(current, a.list_prefix, a.item_no)
        passed = passed_items.text(a.court_no, a.list_prefix, main) if ahead is None else None
        if ahead is None and passed is None:
            continue
        reached = ahead == 0 and current is not None and main_item(current[1]) == main
        stage = "passed" if ahead is None else stage_for(ahead, reached)
        if stage is None:
            continue
        key = f"alert:{a.id}:{stage}"
        if db.scalar(select(Notification.id).where(Notification.user_id == a.user_id, Notification.dedupe_key == key)):
            continue  # already sent: no need to look the advocates up on every poll
        where = f"Court {a.court_no} · Item {main}" + (f" · {a.label}" if a.label else "")
        if ahead is None:
            text = f"Your item {passed}"
        else:
            text = "Your item has been reached" if stage == "reached" else distance_text(ahead)
        names = _advocate_names(db, a)
        title, body = (f"Advocate {names}", f"{where}: {text}") if names else (where, text)
        if notifications.notify(
            db, a.user_id, category="custom_alert", title=title, body=body,
            dedupe_key=key, deep_link="advocatemate://live",
            push_tag=f"alert:{a.id}",
            data={"alert_id": str(a.id), "court_no": a.court_no, "item_no": main, "alert_item_no": a.item_no,
                  "list_prefix": a.list_prefix, "ahead": ahead, "stage": stage, "label": a.label},
        ):
            sent += 1
    return sent
