"""Cause List Monitoring: hearing date after court hours, and notices as soon as a court's list is uploaded."""

from datetime import date, datetime, timedelta
from zoneinfo import ZoneInfo

import pytest
from sqlalchemy import select

from app.core.errors import ServiceUnavailable
from app.db.base import utcnow
from app.db.session import db_session
from app.models import Notification, PublicationStatus, SourceCache
from app.services import cause_list_watch, cause_lists, live_board
from app.tasks import jobs

IST = ZoneInfo("Asia/Kolkata")
DAY, NEXT = date(2026, 11, 18), date(2026, 11, 19)


@pytest.fixture
def queued(monkeypatch):
    calls = []
    monkeypatch.setattr(jobs.sync_uploaded_lists, "apply_async", lambda args, **kw: calls.append(args[0]))
    return calls


def _publish(day, **kw):
    with db_session() as db:
        db.add(PublicationStatus(list_date=day, court_no="3", status="UPLOADED", fetched_at=utcnow(), **kw))


def _status_date(hour, minute, day=DAY):
    with db_session() as db:
        return live_board.publication_status(db, datetime(day.year, day.month, day.day, hour, minute, tzinfo=IST))


def test_date_moves_to_the_next_lists_when_the_court_rises(client):
    _publish(DAY)
    assert _status_date(17, 0)["list_date"] == DAY  # nothing published for the next day yet: never assumed
    _publish(NEXT)
    assert _status_date(16, 14)["list_date"] == DAY
    after = _status_date(16, 15)
    assert after["list_date"] == NEXT and after["monitoring"]["uploaded"] == 1
    assert after["next_check_at"] - after["fetched_at"] == timedelta(seconds=60)
    assert _status_date(9, 0, date(2026, 11, 15))["list_date"] == NEXT  # a Sunday: no lists of its own


def test_todays_figures_are_not_out_of_date_once_the_board_has_moved_on(client):
    with db_session() as db:
        db.add(PublicationStatus(list_date=DAY, court_no="3", status="UPLOADED", fetched_at=utcnow() - timedelta(hours=3)))
    _publish(NEXT)
    s = _status_date(15, 0)
    assert s["list_date"] == DAY and s["stale"] is False


def test_upload_is_read_and_notified_at_once(client, user_headers, fake_aphc, queued):
    assert jobs.poll_publication_status()["uploaded"] == 2
    assert queued == ["2026-11-18"]
    out = jobs.sync_uploaded_lists("2026-11-18")
    assert out["synced"] == 2 and out["advocates"] == 3
    with db_session() as db:
        assert cause_list_watch.waiting_courts(db, DAY) == {}
        assert len(db.scalars(select(Notification).where(Notification.dedupe_key.like("newmatter:%"))).all()) == 3
    # an unchanged board starts nothing and nothing is sent again
    assert jobs.poll_publication_status()["uploaded"] == 0 and len(queued) == 1
    assert jobs.notify_favourites() == {"advocates": 0, "cases": 0}


def test_revised_upload_is_read_again_without_repeating_notices(client, user_headers, fake_aphc, queued):
    jobs.poll_publication_status()
    jobs.sync_uploaded_lists("2026-11-18")
    with db_session() as db:
        db.scalar(select(PublicationStatus).where(PublicationStatus.court_no == "3")).uploaded_at_text = "earlier"
    assert jobs.poll_publication_status()["uploaded"] == 1
    out = jobs.sync_uploaded_lists("2026-11-18")
    assert (out["synced"], out["advocates"]) == (1, 0)


def test_unreadable_court_stays_waiting_and_is_tried_again(client, user_headers, fake_aphc, queued, monkeypatch):
    jobs.poll_publication_status()
    real = cause_lists.sync_court

    def flaky(db, lt, d, court, session=None):
        if court == "1":
            raise ServiceUnavailable("down", code="upstream_unavailable")
        return real(db, lt, d, court, session=session)

    monkeypatch.setattr(cause_lists, "sync_court", flaky)
    assert jobs.sync_uploaded_lists("2026-11-18")["failed"] == 1
    with db_session() as db:
        assert cause_list_watch.waiting_courts(db, DAY) == {"1": 1}
    jobs.poll_publication_status()
    assert len(queued) == 2  # queued again although the board did not change
    monkeypatch.setattr(cause_lists, "sync_court", real)
    assert jobs.sync_uploaded_lists("2026-11-18")["synced"] == 1


def test_only_one_worker_reads_at_a_time(client):
    with cause_list_watch.lease(db_session, "x") as a, cause_list_watch.lease(db_session, "x") as b:
        assert a and not b
    with cause_list_watch.lease(db_session, "x") as c:
        assert c


def test_advocates_are_asked_again_while_lists_are_going_up(client, user_headers, fake_lexika, queued):
    def reads():
        return len([c for c in fake_lexika.calls if c[0] == "advocate_list"])

    jobs.notify_favourites()
    n = reads()
    jobs.notify_favourites()
    assert reads() == n  # nothing new uploaded: the saved list is used
    with db_session() as db:
        cause_list_watch.note_uploaded(db, DAY, ["3"])
        db.get(SourceCache, "advocate_list:12345:2026-11-18").fetched_at = utcnow() - timedelta(minutes=5)
    jobs.notify_favourites()
    assert reads() == n + 1
