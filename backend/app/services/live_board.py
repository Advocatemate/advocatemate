"""Live court display board and cause-list publication status.

Only the backend polls APHC (Celery beat); mobile clients read the stored snapshot.
"""

from __future__ import annotations

import logging
from dataclasses import asdict
from datetime import date, datetime, time, timedelta
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.errors import AppError, ServiceUnavailable
from app.db.base import as_utc, utcnow
from app.models import Court, PublicationStatus
from app.services import (
    board_progress,
    circuit,
    custom_alerts,
    matter_progress,
    notifications,
    passed_over,
    sources,
)
from app.services.upstream_errors import translate_upstream

logger = logging.getLogger(__name__)
IST = ZoneInfo("Asia/Kolkata")
BOARD_KEY = "live_board:displaytext"


def poll_display_board(db: Session) -> int:
    client = sources.aphc_client()
    try:
        with translate_upstream():
            rows = circuit.call(circuit.HCDBS_DISPLAY, client.display_board)
    finally:
        client.close()
    payload = {"rows": [asdict(r) for r in rows]}
    # Keep the snapshot long enough to show as stale, never as current.
    sources.cache_put(db, BOARD_KEY, payload, 24 * 3600)
    try:
        with db.begin_nested():
            passed_over.record_board(db, rows)
    except Exception:  # noqa: BLE001 - never lose the board snapshot because of the passed-over record
        logger.exception("could not record kept-back items from the display board")
    try:
        with db.begin_nested():
            done = board_progress.record_board(db, rows)
            if done:
                notifications.cases_completed(db, done)
    except Exception:  # noqa: BLE001 - never lose the board snapshot because of completion tracking
        logger.exception("could not record board progress from the display board")
    try:
        with db.begin_nested():
            custom_alerts.check_board(db, rows)
    except Exception:  # noqa: BLE001 - alerts never cost the board snapshot
        logger.exception("could not check custom alerts against the display board")
    try:
        with db.begin_nested():
            matter_progress.check_board(db, rows)
    except Exception:  # noqa: BLE001 - progress notices never cost the board snapshot
        logger.exception("could not send matter progress notifications from the display board")
    return len(rows)


def live_board(db: Session, court_no: str | None = None) -> dict:
    s = get_settings()
    payload, fetched_at, _ = sources.cache_get(db, BOARD_KEY, allow_stale=True)
    if payload is None:
        raise ServiceUnavailable("Live court display data has not been received yet.", code="board_unavailable")
    age = (utcnow() - fetched_at).total_seconds()
    stale = age > s.live_board_stale_seconds
    rows = payload["rows"]
    if court_no:
        rows = [r for r in rows if r["court_no"] == court_no]
    rows = sorted(rows, key=lambda r: int(r["court_no"]) if r["court_no"].isdigit() else 9999)
    # Observed pace (minutes per item) for the live ETA; only while the snapshot is current.
    paces = {} if stale else board_progress.court_paces(db)
    done = board_progress.completed_items(db)
    rows = [{**r, "minutes_per_item": paces.get(r["court_no"]), "completed_items": done.get(r["court_no"], [])}
            for r in rows]
    return {
        "fetched_at": fetched_at,
        "age_seconds": int(age),
        "stale": stale,
        "is_current": not stale,
        "stale_after_seconds": s.live_board_stale_seconds,
        "source": "aphc.gov.in/Hcdbs/displaytext.jsp",
        "courts": rows,
        "note": None
        if not stale
        else "This display data is out of date. It is NOT the current court position.",
    }


# ------------------------------------------------------------------ publication
def poll_publication_status(db: Session) -> dict:
    client = sources.aphc_client()
    try:
        with translate_upstream():
            board = circuit.call(circuit.HCDBS_PUBLICATION, client.publication_board)
    finally:
        client.close()
    changes = []
    uploaded = []  # courts whose list is new or was uploaded again since the last reading
    read_at = utcnow()  # one time for the whole reading: publication_status shows only the latest one
    for r in board.rows:
        row = db.scalar(
            select(PublicationStatus).where(
                PublicationStatus.list_date == board.list_date, PublicationStatus.court_no == r.court_no
            )
        )
        is_new = row is None
        if is_new:
            row = PublicationStatus(list_date=board.list_date, court_no=r.court_no, status=r.status)
            db.add(row)
            changes.append((r.court_no, None, r.status))
        elif row.status != r.status:
            changes.append((r.court_no, row.status, r.status))
        if r.status == "UPLOADED" and (is_new or row.status != r.status
                                       or row.uploaded_at_text != r.uploaded_at_text):
            uploaded.append(r.court_no)
        row.status = r.status
        row.bench_code = r.bench_code
        row.coram = r.coram
        row.uploaded_at_text = r.uploaded_at_text
        row.pdf_path = r.pdf_path
        row.fetched_at = read_at
        court = db.get(Court, r.court_no)
        if court is None:
            db.add(Court(court_no=r.court_no, bench_code=r.bench_code, coram=r.coram))
        else:
            court.bench_code, court.coram = r.bench_code, r.coram
    db.flush()
    return {"list_date": board.list_date, "changes": changes, "uploaded": uploaded}


NOT_SITTING_STATUSES = {"ON LEAVE", "LEAVE", "OD", "NOT SITTING", "NOT APPLICABLE", "N/A", "NA"}


def configured_court_numbers(spec: str | None = None) -> list[str]:
    """"1-35" / "1-30,33" -> ["1", ..., "35"]; invalid parts are ignored."""
    out: set[int] = set()
    for part in (spec if spec is not None else get_settings().configured_courts).split(","):
        part = part.strip()
        try:
            if "-" in part:
                lo, hi = (int(x) for x in part.split("-", 1))
                out.update(range(lo, hi + 1))
            elif part:
                out.add(int(part))
        except ValueError:
            continue
    return [str(n) for n in sorted(n for n in out if n > 0)]


def _court_key(c: str):
    return (0, int(c)) if c.isdigit() else (1, c)


def cause_list_monitoring(rows) -> dict:
    """How far the courts' cause lists for the date are published, from what the upload board shows.

    Observed = courts on the board; uploaded / not sitting (on leave, other duty) / pending (anything else,
    e.g. IN PROCESS) split the observed ones; not observed = configured courts the board does not show, whose
    status is unknown (their absence says nothing about pending or not sitting).
    """
    configured = configured_court_numbers()
    by_court = {r.court_no: (r.status or "").strip().upper() for r in rows}
    uploaded = sorted((c for c, st in by_court.items() if st == "UPLOADED"), key=_court_key)
    not_sitting = sorted((c for c, st in by_court.items() if st in NOT_SITTING_STATUSES), key=_court_key)
    pending = sorted((c for c, st in by_court.items() if st != "UPLOADED" and st not in NOT_SITTING_STATUSES),
                     key=_court_key)
    not_observed = [c for c in configured if c not in by_court]
    return {
        "configured_courts": len(configured),
        "observed": len(by_court),
        "uploaded": len(uploaded),
        "pending": len(pending),
        "not_sitting": len(not_sitting),
        "not_observed": len(not_observed),
        "pending_courts": pending,
        "not_sitting_courts": not_sitting,
        "not_observed_courts": not_observed,
        "note": "Not observed means status unknown; absence does not establish pending or not sitting.",
    }


def court_day_over(now: datetime | None = None) -> bool:
    """Whether the court has risen for the day (IST)."""
    return (now or utcnow()).astimezone(IST).time() >= time.fromisoformat(get_settings().court_day_end)


def monitored_date(db: Session, latest: date, now: datetime | None = None) -> date:
    """The hearing date Cause List Monitoring shows: the newest date APHC is publishing, except that on a court
    day the day's own lists stay until the court rises, even if the next date's are already going up."""
    now = now or utcnow()
    today = now.astimezone(IST).date()
    if latest > today and not court_day_over(now) and db.scalar(
            select(PublicationStatus.id).where(PublicationStatus.list_date == today).limit(1)):
        return today
    return latest


def publication_status(db: Session, now: datetime | None = None) -> dict:
    latest = db.scalar(select(PublicationStatus.list_date).order_by(PublicationStatus.list_date.desc()).limit(1))
    if latest is None:
        try:
            poll_publication_status(db)
        except AppError as e:
            raise ServiceUnavailable("Cause-list publication status is not available yet.", code="status_unavailable") from e
        latest = db.scalar(select(PublicationStatus.list_date).order_by(PublicationStatus.list_date.desc()).limit(1))
    last_read = db.scalar(select(func.max(PublicationStatus.fetched_at)))
    latest = monitored_date(db, latest, now)
    rows = db.scalars(select(PublicationStatus).where(PublicationStatus.list_date == latest)).all()
    fetched = max((as_utc(r.fetched_at) for r in rows), default=None)
    # APHC takes some courts off the board again (e.g. shown IN PROCESS the evening before, gone by morning).
    # Their old rows are kept but are not "observed" any more: count only what the latest reading showed.
    rows = [r for r in rows if fetched - as_utc(r.fetched_at) < timedelta(minutes=1)]
    # The board shows one date at a time, so its age is that of the last reading, whichever date it was for.
    last_read = as_utc(last_read) if last_read else None
    stale = last_read is None or utcnow() - last_read > timedelta(minutes=get_settings().publication_poll_minutes * 3)
    counts: dict[str, int] = {}
    for r in rows:
        counts[r.status] = counts.get(r.status, 0) + 1
    return {
        "list_date": latest,
        "fetched_at": last_read,
        "next_check_at": last_read + timedelta(seconds=get_settings().publication_poll_seconds) if last_read else None,
        "stale": stale,
        "summary": counts,
        "courts": sorted(
            [
                {
                    "court_no": r.court_no,
                    "bench_code": r.bench_code,
                    "coram": r.coram,
                    "status": r.status,
                    "uploaded_at": r.uploaded_at_text,
                    "has_pdf": bool(r.pdf_path),
                }
                for r in rows
            ],
            key=lambda x: int(x["court_no"]),
        ),
        "source": "aphc.gov.in/Hcdbs/online_board.jsp",
        "monitoring": cause_list_monitoring(rows),
    }
