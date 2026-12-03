"""Custom alerts: a user watches one court item for a hearing date and is told as the board approaches it.

Notifications come only from what the APHC display board shows for that court (the backend's poll):
once when the item is within 5 items, once within 2, and once when the board shows the item itself.
"""

from __future__ import annotations

import re
import uuid
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.errors import AppError, Conflict, NotFound
from app.models import CustomAlert
from app.services import notifications
from app.services.board_progress import parse_current
from app.services.passed_over import court_date

MAX_PER_DATE = 50
MAX_DAYS_AHEAD = 30
NEAR, VERY_NEAR = 5, 2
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


def list_alerts(db: Session, user_id: uuid.UUID, list_date: date | None = None) -> list[dict]:
    d = list_date or court_date()
    rows = db.scalars(select(CustomAlert).where(CustomAlert.user_id == user_id, CustomAlert.list_date == d)
                      .order_by(CustomAlert.created_at))
    return [serialize(a) for a in rows]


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
    return serialize(a)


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
    sent = 0
    for a in alerts:
        current = board.get(a.court_no)
        ahead = items_ahead(current, a.list_prefix, a.item_no)
        if ahead is None:
            continue
        reached = current == (a.list_prefix, a.item_no)
        if reached:
            stage, body = "reached", "Your item has been reached"
        elif ahead <= VERY_NEAR:
            stage, body = "near2", ("1 item ahead" if ahead == 1 else f"{ahead} items ahead")
        elif ahead <= NEAR:
            stage, body = "near5", f"{ahead} items ahead"
        else:
            continue
        title = f"Court {a.court_no} · Item {a.item_no}" + (f" · {a.label}" if a.label else "")
        if notifications.notify(
            db, a.user_id, category="custom_alert", title=title, body=body,
            dedupe_key=f"alert:{a.id}:{stage}", deep_link="advocatemate://live",
            push_tag=f"alert:{a.id}",
            data={"alert_id": str(a.id), "court_no": a.court_no, "item_no": a.item_no,
                  "list_prefix": a.list_prefix, "ahead": ahead, "stage": stage, "label": a.label},
        ):
            sent += 1
    return sent
