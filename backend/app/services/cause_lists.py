"""Daily / weekly / supplementary cause lists from APHC Hcdbs (court-wise flow)."""

from __future__ import annotations

import logging
from dataclasses import asdict
from datetime import date, timedelta

from sqlalchemy import delete, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.errors import AppError
from app.db.base import as_utc, utcnow
from app.db.session import release_connection
from app.integrations.aphc import parsers
from app.integrations.aphc.client import LIST_TYPES
from app.models import CauseList, CauseListItem, Court
from app.services import circuit, sources
from app.services.cases import get_or_create_case
from app.services.upstream_errors import translate_upstream
from app.utils.case_identity import CaseIdentity, InvalidCaseIdentity

logger = logging.getLogger(__name__)
MIN_FORCED_REFRESH = timedelta(minutes=5)


def validate_list_type(list_type: str) -> str:
    lt = (list_type or "").upper()
    if lt in ("DAILY", "WEEKLY", "SUPPLEMENTARY"):
        lt = lt[0]
    if lt not in LIST_TYPES:
        raise AppError("list_type must be D (daily), W (weekly) or S (supplementary)", status_code=422)
    return lt


def _refresh_later(list_type: str, list_date: date | None = None, court_no: str | None = None) -> None:
    """Have a worker refresh a saved list; without a queue the saved copy is still served."""
    from app.tasks.jobs import refresh_saved_list

    try:
        refresh_saved_list.apply_async((list_type, list_date.isoformat() if list_date else None, court_no),
                                       retry=False, ignore_result=True, expires=600)
    except Exception:  # noqa: BLE001 - the list on screen matters more than its refresh
        logger.warning("could not queue a cause-list refresh")


def _failure_key(list_type: str, list_date: date | None, court_no: str | None) -> str:
    return f"refresh_failed:{list_type}:{list_date.isoformat() if list_date else '-'}:{court_no or '-'}"


def note_refresh_failed(db: Session, list_type: str, list_date: date | None, court_no: str | None) -> None:
    sources.cache_put(db, _failure_key(list_type, list_date, court_no), {}, get_settings().cause_list_cache_minutes * 60)


def _refresh_failed(db: Session, list_type: str, list_date: date | None = None, court_no: str | None = None) -> bool:
    """Whether the last background refresh failed. Only then is a saved list "stale": the app tells users that the
    court's website could not be reached."""
    return sources.cache_get(db, _failure_key(list_type, list_date, court_no))[2]


def _recent_enough(fetched_at) -> bool:
    limit = timedelta(minutes=get_settings().cause_list_saved_max_minutes)
    return fetched_at is not None and utcnow() - as_utc(fetched_at) <= limit


# ------------------------------------------------------------------ dates
def available_dates(db: Session, list_type: str, *, saved_first: bool = False) -> dict:
    """``saved_first``: show a recent saved copy at once and refresh it in the background."""
    lt = validate_list_type(list_type)
    key = f"dates:{lt}"
    payload, fetched_at, fresh = sources.cache_get(db, key, allow_stale=True)
    if saved_first and not fresh and payload is not None and _recent_enough(fetched_at):
        _refresh_later(lt)
        return {"list_type": lt, "dates": payload["dates"], "fetched_at": fetched_at, "stale": _refresh_failed(db, lt)}
    if not fresh:
        release_connection(db)
        try:
            with translate_upstream():
                client = sources.aphc_client()
                try:
                    dates = circuit.call(circuit.HCDBS_CAUSE_LIST, lambda: client.list_dates(lt))
                finally:
                    client.close()
            payload = {"dates": [d.isoformat() for d in dates]}
            fetched_at = sources.cache_put(db, key, payload, get_settings().cause_list_cache_minutes * 60)
            fresh = True
        except AppError:
            if payload is None:
                raise
    return {"list_type": lt, "dates": payload["dates"], "fetched_at": fetched_at, "stale": not fresh}


# ------------------------------------------------------------------ courts
def courts_for(db: Session, list_type: str, list_date: date, *, saved_first: bool = False) -> dict:
    lt = validate_list_type(list_type)
    key = f"courts:{lt}:{list_date.isoformat()}"
    payload, fetched_at, fresh = sources.cache_get(db, key, allow_stale=True)
    if saved_first and not fresh and payload is not None and _recent_enough(fetched_at):
        _refresh_later(lt, list_date)
        fresh = not _refresh_failed(db, lt, list_date)
    elif not fresh:
        release_connection(db)
        try:
            with translate_upstream():
                def fetch():
                    with sources.aphc_client().session(lt, list_date) as sess:
                        return sess.courts()

                options = circuit.call(circuit.HCDBS_CAUSE_LIST, fetch)
            payload = {"courts": [asdict(o) for o in options]}
            fetched_at = sources.cache_put(db, key, payload, get_settings().cause_list_cache_minutes * 60)
            fresh = True
        except AppError:
            if payload is None:
                raise
    # Attach case counts for courts we have already synced.
    synced = {
        cl.court_no: cl
        for cl in db.scalars(select(CauseList).where(CauseList.list_type == lt, CauseList.list_date == list_date))
    }
    courts = []
    for c in payload["courts"]:
        cl = synced.get(c["court_no"])
        courts.append(
            {
                "court_no": c["court_no"],
                "court_name": c["court_name"],
                "case_count": cl.item_count if cl and cl.status != "failed" else None,
                "bench": cl.bench if cl else None,
                "synced_at": as_utc(cl.fetched_at) if cl else None,
            }
        )
    return {"list_type": lt, "list_date": list_date, "courts": courts, "fetched_at": fetched_at, "stale": not fresh}


# ------------------------------------------------------------------ court listing
def _store(db: Session, lt: str, list_date: date, court_no: str, parsed: parsers.ParsedCauseList) -> CauseList:
    cl = db.scalar(
        select(CauseList)
        .where(CauseList.list_type == lt, CauseList.list_date == list_date, CauseList.court_no == court_no)
        .with_for_update()
    )
    if cl is None:
        cl = CauseList(list_type=lt, list_date=list_date, court_no=court_no)
        try:
            with db.begin_nested():
                db.add(cl)
                db.flush()
        except IntegrityError:
            cl = db.scalar(
                select(CauseList)
                .where(CauseList.list_type == lt, CauseList.list_date == list_date, CauseList.court_no == court_no)
                .with_for_update()
            )
    new_hash = parsed.content_hash()
    cl.bench = parsed.bench
    cl.headings = parsed.headings
    cl.fetched_at = utcnow()
    cl.error = None
    cl.status = "synced" if parsed.items else "empty"
    if cl.content_hash == new_hash and cl.item_count == len(parsed.items):
        return cl
    db.execute(delete(CauseListItem).where(CauseListItem.cause_list_id == cl.id))
    for it in parsed.items:
        case_id = None
        try:
            case_id = get_or_create_case(db, CaseIdentity.parse_slash(it.case_display)).id
        except InvalidCaseIdentity:
            logger.info("cause list row without parseable case number kept as display-only")
        db.add(
            CauseListItem(
                cause_list_id=cl.id,
                sequence=it.sequence,
                item_no=it.item_no,
                list_section=it.list_section,
                stage=it.stage,
                case_id=case_id,
                case_display=it.case_display[:64],
                applications=[asdict(a) for a in it.applications],
                petitioner=it.petitioner,
                respondent=it.respondent,
                petitioner_advocates=it.petitioner_advocates,
                respondent_advocates=it.respondent_advocates,
                district=it.district,
                remarks=it.remarks,
            )
        )
    cl.content_hash = new_hash
    cl.item_count = len(parsed.items)
    court = db.get(Court, court_no)
    if court is None:
        db.add(Court(court_no=court_no, coram=parsed.bench))
    elif parsed.bench:
        court.coram = parsed.bench
    db.flush()
    return cl


def sync_court(db: Session, list_type: str, list_date: date, court_no: str, session=None) -> CauseList:
    lt = validate_list_type(list_type)

    def fetch():
        if session is not None:
            return session.court_list(court_no)
        with sources.aphc_client().session(lt, list_date) as sess:
            return sess.court_list(court_no)

    release_connection(db)
    with translate_upstream():
        parsed = circuit.call(circuit.HCDBS_CAUSE_LIST, fetch)
    return _store(db, lt, list_date, court_no, parsed)


def get_court_listing(db: Session, list_type: str, list_date: date, court_no: str, refresh: bool = False, *,
                      saved_first: bool = False) -> dict:
    lt = validate_list_type(list_type)
    if not court_no.isdigit():
        raise AppError("court_no must be numeric", status_code=422)
    cl = db.scalar(
        select(CauseList).where(CauseList.list_type == lt, CauseList.list_date == list_date, CauseList.court_no == court_no)
    )
    ttl = timedelta(minutes=get_settings().cause_list_cache_minutes)
    age = utcnow() - as_utc(cl.fetched_at) if cl else None
    needs = cl is None or age > ttl or (refresh and age > MIN_FORCED_REFRESH)
    stale = False
    if (needs and saved_first and not refresh and cl is not None and cl.status == "synced"
            and age <= timedelta(hours=get_settings().court_list_saved_max_hours)):
        _refresh_later(lt, list_date, court_no)
        return with_pdf_check(db, cl, stale=_refresh_failed(db, lt, list_date, court_no))
    if needs:
        try:
            cl = sync_court(db, lt, list_date, court_no)
        except AppError:
            if cl is None:
                from app.services import cause_list_pdfs

                fallback = cause_list_pdfs.fallback_listing(db, lt, list_date, court_no,
                                                            reason="online_list_unavailable")
                if fallback is not None:
                    return fallback
                raise
            stale = True
    return with_pdf_check(db, cl, stale=stale)


def with_pdf_check(db: Session, cl: CauseList, *, stale: bool = False) -> dict:
    """Serialize an online list, checked against the official court PDF when one is available."""
    from app.services import cause_list_pdfs

    if cl.status == "empty" or not cl.items:
        fallback = cause_list_pdfs.fallback_listing(db, cl.list_type, cl.list_date, cl.court_no,
                                                    reason="online_list_empty")
        if fallback is not None:
            return fallback
    out = serialize_cause_list(cl, stale=stale)
    summary, per_item = cause_list_pdfs.verification(db, cl)
    out["items_source"] = "online_list"
    out["pdf_verification"] = summary
    for item in out["items"]:
        item["pdf_check"] = per_item.get(item["sequence"])
    return out


def serialize_item(it: CauseListItem) -> dict:
    return {
        "sequence": it.sequence,
        "item_no": it.item_no,
        "case_id": str(it.case_id) if it.case_id else None,
        "case_number": it.case_display,
        "applications": it.applications or [],
        "petitioner": it.petitioner,
        "respondent": it.respondent,
        "petitioner_advocates": it.petitioner_advocates or [],
        "respondent_advocates": it.respondent_advocates or [],
        "district": it.district,
        "list_section": it.list_section,
        "stage": it.stage,
        "remarks": it.remarks,
    }


def serialize_cause_list(cl: CauseList, *, stale: bool = False) -> dict:
    return {
        "list_type": cl.list_type,
        "list_date": cl.list_date,
        "court_no": cl.court_no,
        "bench": cl.bench,
        "headings": cl.headings or [],
        "status": cl.status,
        "total_cases": cl.item_count,
        "fetched_at": as_utc(cl.fetched_at),
        "stale": stale,
        "source": "aphc.gov.in/Hcdbs (court-wise cause list)",
        "items": [serialize_item(i) for i in cl.items],
    }


def sync_all_courts(db_factory, list_type: str, list_date: date) -> dict:
    """Background sync of every court for one list (one upstream session, throttled)."""
    lt = validate_list_type(list_type)
    ok, failed = 0, []
    client = sources.aphc_client()
    with client.session(lt, list_date) as sess:
        options = circuit.call(circuit.HCDBS_CAUSE_LIST, sess.courts)
        for opt in options:
            try:
                with db_factory() as db:
                    sync_court(db, lt, list_date, opt.court_no, session=sess)
                ok += 1
            except AppError as e:
                failed.append({"court_no": opt.court_no, "error": e.code})
                if e.code in ("source_paused",):
                    break
    return {"list_type": lt, "list_date": list_date.isoformat(), "synced": ok, "failed": failed}
