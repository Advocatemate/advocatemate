"""Cause List Monitoring: from "APHC uploaded a court's list" to the matter notice on the phone.

Two layers, as in the monitoring specification:

* the watcher (every minute, ``live_board.poll_publication_status``) reads APHC's upload board. A court whose list
  is new, or was uploaded again, is noted here as waiting (``note_uploaded``) and ``sync_uploaded`` reads those
  courts' lists straight away, then checks the advocates printed in them;
* the regular check (``check_matters``: every 5 minutes from 16:00, every 15 before that) covers every followed
  advocate, whether or not the watcher saw anything.

A matter is only ever notified from the advocate-code-wise list. Names printed in a court's list just decide whose
list to ask for first. Notices are de-duplicated per matter, so running either layer again sends nothing twice.
"""

from __future__ import annotations

import logging
from contextlib import contextmanager
from datetime import date, timedelta

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.db.base import as_utc, utcnow
from app.models import (
    Advocate,
    AdvocateProfile,
    CauseList,
    CauseListItem,
    FavouriteAdvocate,
    FavouriteCase,
    PublicationStatus,
    SourceCache,
)
from app.services import advocates, cause_lists, notifications, sources

logger = logging.getLogger(__name__)

BATCH = 6  # courts read before the advocates in them are checked, so the first notices do not wait for the last court
MAX_ATTEMPTS = 10  # a list that cannot be read this often is left to the scheduled syncs
LEASE_SECONDS = 330  # longer than a task may run
# Advocate-wise lists can appear a little after the court's own upload: ask again soon while lists are going up.
UPLOADING_WINDOW = timedelta(hours=1)
RECHECK_AFTER = timedelta(minutes=4)
MAX_CODES = 400


@contextmanager
def lease(db_factory, name: str):
    """True for one worker at a time; the others skip (the holder also takes up work noted meanwhile)."""
    key = f"lease:{name}"
    try:
        with db_factory() as db:
            row = db.get(SourceCache, key, with_for_update=True)
            got = row is None or as_utc(row.expires_at) <= utcnow()
            if got:
                sources.cache_put(db, key, {}, LEASE_SECONDS)
    except IntegrityError:
        got = False
    try:
        yield got
    finally:
        if got:
            with db_factory() as db:
                sources.cache_put(db, key, {}, 0)


# ------------------------------------------------------------------ courts waiting to be read
def _waiting_key(list_date: date) -> str:
    return f"uploaded_waiting:{list_date.isoformat()}"


def waiting_courts(db: Session, list_date: date, *, lock: bool = False) -> dict[str, int]:
    """Court -> how often reading its list has failed."""
    row = db.get(SourceCache, _waiting_key(list_date), with_for_update=lock, populate_existing=True)
    return dict(row.payload) if row else {}


def _save_waiting(db: Session, list_date: date, courts: dict[str, int]) -> None:
    sources.cache_put(db, _waiting_key(list_date), courts, 24 * 3600)


def note_uploaded(db: Session, list_date: date, courts: list[str]) -> bool:
    """Remember newly uploaded courts. Returns whether any court is waiting to be read."""
    waiting = waiting_courts(db, list_date, lock=True)
    if courts:
        waiting.update(dict.fromkeys(courts, 0))
        _save_waiting(db, list_date, waiting)
        sources.cache_put(db, f"uploaded_at:{list_date.isoformat()}", {}, 24 * 3600)
        # The app's date and court pickers must offer the new list now, not when their saved copy runs out.
        for key in ("dates:D", f"courts:D:{list_date.isoformat()}"):
            row = db.get(SourceCache, key)
            if row is not None:
                row.expires_at = utcnow()
    return bool(waiting)


def _done(db_factory, list_date: date, court_no: str, *, ok: bool) -> None:
    with db_factory() as db:
        waiting = waiting_courts(db, list_date, lock=True)
        tries = waiting.pop(court_no, 0) + 1
        if not ok and tries < MAX_ATTEMPTS:
            waiting[court_no] = tries
        _save_waiting(db, list_date, waiting)


def sync_uploaded(db_factory, list_date: date) -> dict | str:
    """Read the lists of the courts that are waiting, and notify the matters found in them."""
    out = {"list_date": list_date.isoformat(), "synced": 0, "failed": 0, "advocates": 0, "cases": 0}
    with lease(db_factory, f"sync:{list_date.isoformat()}") as got:
        if not got:
            return "already_running"
        tried: set[str] = set()
        while True:
            with db_factory() as db:
                batch = [c for c in sorted(waiting_courts(db, list_date), key=lambda c: (len(c), c))
                         if c not in tried][:BATCH]
            if not batch:
                return out
            tried.update(batch)
            read = []
            with sources.aphc_client().session("D", list_date) as session:
                for court in batch:
                    try:
                        with db_factory() as db:
                            cause_lists.sync_court(db, "D", list_date, court, session=session)
                        read.append(court)
                    except AppError as e:
                        logger.warning("uploaded list of court %s could not be read: %s", court, e.code)
                    _done(db_factory, list_date, court, ok=court in read)
            out["synced"] += len(read)
            out["failed"] += len(batch) - len(read)
            if read:
                with db_factory() as db:
                    codes = codes_printed_in(db, list_date, read)
                found = check_matters(db_factory, list_date, codes, force=True)
                out["advocates"] += found["advocates"]
                out["cases"] += found["cases"]


# ------------------------------------------------------------------ matters
def followed_codes(db: Session) -> list[str]:
    codes = set(db.scalars(select(FavouriteAdvocate.advocate_code)))
    codes |= set(db.scalars(select(AdvocateProfile.advocate_code).where(AdvocateProfile.advocate_code.is_not(None))))
    return sorted(codes)[:MAX_CODES]


def codes_printed_in(db: Session, list_date: date, courts: list[str]) -> list[str]:
    """Followed advocates whose name is printed in these courts' lists for the date."""
    printed = {
        notifications.name_key(n)
        for pet, res in db.execute(
            select(CauseListItem.petitioner_advocates, CauseListItem.respondent_advocates).join(CauseList)
            .where(CauseList.list_type == "D", CauseList.list_date == list_date, CauseList.court_no.in_(courts)))
        for n in [*(pet or []), *(res or [])]
    }
    codes = followed_codes(db)
    names = db.execute(select(Advocate.advocate_code, Advocate.name).where(Advocate.advocate_code.in_(codes)))
    keys = [(code, notifications.name_key(name)) for code, name in names]
    return sorted(code for code, key in keys if key and any(key in p for p in printed))


def target_date(db: Session) -> date | None:
    """The newest hearing date the court has published anything for."""
    board = db.scalar(select(func.max(PublicationStatus.list_date)))
    try:
        dates = cause_lists.available_dates(db, "D")["dates"]
    except AppError:
        dates = []
    return max([d for d in (board, date.fromisoformat(dates[0]) if dates else None) if d], default=None)


def _recheck(db: Session, code: str, list_date: date) -> bool:
    """While lists are going up, an advocate's saved list is too old after a few minutes (otherwise its normal
    30 minutes apply)."""
    _, uploaded_at, _ = sources.cache_get(db, f"uploaded_at:{list_date.isoformat()}", allow_stale=True)
    if uploaded_at is None or utcnow() - uploaded_at > UPLOADING_WINDOW:
        return False
    _, read_at, _ = sources.cache_get(db, f"advocate_list:{code}:{list_date.isoformat()}", allow_stale=True)
    return read_at is None or utcnow() - read_at > RECHECK_AFTER


def check_matters(db_factory, list_date: date, codes: list[str] | None = None, *, force: bool = False) -> dict:
    """"New matter found" for followed advocates' matters on the date, and saved cases listed on it. Reading an
    advocate's list also stores the matters, so they are tracked live on the hearing day."""
    sent = {"advocates": 0, "cases": 0}
    if codes is None:
        with db_factory() as db:
            codes = followed_codes(db)
    for code in codes:
        try:
            with db_factory() as db:
                refresh = force or _recheck(db, code, list_date)
                listing = advocates.advocate_cause_list(db, code, list_date, refresh=refresh)
                sent["advocates"] += notifications.new_matters_found(db, code, list_date, listing)
        except AppError:
            continue
    with db_factory() as db:
        rows = db.execute(
            select(CauseListItem.case_id, CauseList.court_no, CauseListItem.item_no)
            .join(CauseList).where(CauseList.list_date == list_date,
                                   CauseListItem.case_id.in_(select(FavouriteCase.case_id)))).all()
        for case_id, court_no, item_no in rows:
            sent["cases"] += notifications.favourite_case_listed(db, case_id, list_date, court_no, item_no)
    return sent
