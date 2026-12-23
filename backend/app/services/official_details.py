"""Additional case details from the court's own case page, loaded when a case is opened.

The saved copy is served while it is recent; when a refresh fails the last good copy is kept and marked stale.
"""

from __future__ import annotations

import threading
import uuid
from datetime import timedelta

from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core import rate_limit
from app.core.config import get_settings
from app.core.errors import AppError
from app.db.base import as_utc, utcnow
from app.db.session import release_connection
from app.integrations.aphc.case_details import PARSER_VERSION
from app.models import Case, OfficialCaseDetails
from app.services import circuit, sources
from app.services.cases import identity_of
from app.services.upstream_errors import translate_upstream

SOURCE = "aphc.gov.in/Hcdbs (case details)"
MIN_FORCED_REFRESH = timedelta(minutes=5)
FETCHES_PER_HOUR = 120  # per user; saved copies are not counted
# Opening the same case twice at once asks the court once: the second waits, then finds the saved copy.
_locks = [threading.Lock() for _ in range(64)]


def saved(db: Session, case_id: uuid.UUID) -> OfficialCaseDetails | None:
    return db.get(OfficialCaseDetails, case_id)


def _due(row: OfficialCaseDetails | None, refresh: bool) -> bool:
    if row is None or row.parser_version != PARSER_VERSION:
        return True
    age = utcnow() - as_utc(row.fetched_at)
    return age > (MIN_FORCED_REFRESH if refresh else timedelta(hours=get_settings().official_details_cache_hours))


def _payload(row: OfficialCaseDetails, *, stale: bool) -> dict:
    return {"details": row.details, "fetched_at": as_utc(row.fetched_at), "stale": stale, "source": SOURCE}


def _store(db: Session, case_id: uuid.UUID, details: dict) -> OfficialCaseDetails:
    row = db.get(OfficialCaseDetails, case_id, populate_existing=True)
    if row is None:
        try:
            with db.begin_nested():
                row = OfficialCaseDetails(case_id=case_id, details=details, parser_version=PARSER_VERSION,
                                          fetched_at=utcnow())
                db.add(row)
                db.flush()
            return row
        except IntegrityError:  # another process saved it meanwhile
            row = db.get(OfficialCaseDetails, case_id, populate_existing=True)
    row.details, row.parser_version, row.fetched_at = details, PARSER_VERSION, utcnow()
    db.flush()
    return row


def load(db: Session, case: Case, *, refresh: bool = False, user_id: uuid.UUID | None = None) -> dict:
    row = saved(db, case.id)
    if not _due(row, refresh):
        return _payload(row, stale=False)
    case_id, identity = case.id, identity_of(case)
    release_connection(db)
    with _locks[case_id.int % len(_locks)]:
        row = db.get(OfficialCaseDetails, case_id, populate_existing=True)
        if not _due(row, refresh):
            return _payload(row, stale=False)
        release_connection(db)
        try:
            if user_id is not None:
                rate_limit.hit(f"official-details:{user_id}", FETCHES_PER_HOUR, 3600)
            with translate_upstream():
                client = sources.aphc_client()
                try:
                    details = circuit.call(circuit.HCDBS_CASE_DETAILS, lambda: client.case_details(identity))
                finally:
                    client.close()
        except AppError:
            if row is None:
                raise
            return _payload(row, stale=True)
        row = _store(db, case_id, details)
        db.commit()  # before the lock goes, so whoever waits finds it
        return _payload(row, stale=False)
