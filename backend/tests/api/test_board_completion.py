"""Display-board progress: "Case Completed" only on what the board shows, and each court's observed pace."""

from datetime import timedelta

from sqlalchemy import select

from app.db.base import utcnow
from app.db.session import db_session
from app.models import AdvocateCaseLink, BoardItemObservation, Notification
from app.services import board_progress, live_board, notifications, passed_over
from app.services.cases import get_or_create_case
from app.utils.case_identity import CaseIdentity
from tests.conftest import auth, login


def _row(court="3", current="D-1", kept=None, pending=(), state="in_progress"):
    return {"court_no": court, "state": state, "current_item": current, "kept_back": kept,
            "pending_serials": list(pending), "coram": None}


def _link(db, code="12345", court="3", item="1", list_type="Daily", case="WP/11111/2026"):
    case_obj = get_or_create_case(db, CaseIdentity.parse(case))
    db.add(AdvocateCaseLink(advocate_code=code, case_id=case_obj.id, list_date=passed_over.court_date(),
                            court_no=court, item_no=item, list_type=list_type, source="test"))
    db.flush()
    return case_obj


def _polls(db, *rows_per_poll, start=None):
    t = start or utcnow()
    done = []
    for i, rows in enumerate(rows_per_poll):
        done += board_progress.record_board(db, rows, observed_at=t + timedelta(minutes=i))
    return done


def test_parse_current_item():
    assert board_progress.parse_current("D-24.1") == ("D", "24.1")
    assert board_progress.parse_current("s-3") == ("S", "3")
    assert board_progress.parse_current("D-0x") is None and board_progress.parse_current(None) is None


def test_item_completes_only_after_the_board_moves_on_twice():
    with db_session() as db:
        assert _polls(db, [_row(current="D-1")], [_row(current="D-2")]) == []  # moved on once: not yet
        done = board_progress.record_board(db, [_row(current="D-2")], observed_at=utcnow() + timedelta(minutes=5))
        assert [(d.court_no, d.list_prefix, d.item_no) for d in done] == [("3", "D", "1")]
        # confirmed once only
        assert board_progress.record_board(db, [_row(current="D-3")], observed_at=utcnow() + timedelta(minutes=6)) \
            == []


def test_kept_back_item_is_never_completed():
    with db_session() as db:
        done = _polls(db, [_row(current="D-4")], [_row(current="D-5", kept="4")], [_row(current="D-5", kept="4")],
                      [_row(current="D-6", pending=["4"])])
        assert all(d.item_no != "4" for d in done)
        o = db.scalar(select(BoardItemObservation).where(BoardItemObservation.item_no == "4"))
        assert o.outcome == "kept_back"


def test_item_that_only_disappears_is_not_completed():
    with db_session() as db:
        done = _polls(db, [_row(current="D-9")], [_row(current=None, state="not_in_session")],
                      [_row(current=None, state="not_in_session")], [_row(current=None, state="not_in_session")])
        assert done == []
        o = db.scalar(select(BoardItemObservation).where(BoardItemObservation.item_no == "9"))
        assert o.outcome is None and o.left_at is None


def test_observed_pace_per_court():
    t = utcnow()
    with db_session() as db:
        for minutes, item in [(0, "D-1"), (4, "D-3"), (10, "D-6"), (11, "D-6")]:
            board_progress.record_board(db, [_row(current=item)], observed_at=t + timedelta(minutes=minutes))
        board_progress.record_board(db, [_row(court="7", current="D-1")], observed_at=t)
        paces = board_progress.court_paces(db)
    assert paces == {"3": 2.0}  # 10 minutes for 5 items; court 7 has not moved yet


def test_case_completed_notifies_own_and_favourite_advocate_users_once(client, user_headers):
    other = auth(login(client, code="67890", email="adv.two@example.com"))
    assert client.post("/api/v1/favourites/advocates", headers=other, json={"advocate_code": "12345"}).status_code \
        == 201
    with db_session() as db:
        case = _link(db)
        done = _polls(db, [_row(current="D-1")], [_row(current="D-2")], [_row(current="D-2")])
        assert notifications.cases_completed(db, done) == 2
        assert notifications.cases_completed(db, done) == 0  # never twice for the same completion
    for headers in (user_headers, other):
        items = client.get("/api/v1/notifications", headers=headers).json()["items"]
        completed = [n for n in items if n["category"] == "case_completed"]
        assert len(completed) == 1
        n = completed[0]
        assert n["title"] == "Case Completed"
        assert "WP/11111/2026" in n["body"] and "Court 3, Item 1 has been completed" in n["body"]
        assert n["deep_link"] == f"advocatemate://cases/{case.id}"
        assert n["data"]["status"] == "completed" and n["data"]["court_no"] == "3"


def test_supplementary_link_is_not_completed_by_a_daily_item(client, user_headers):
    with db_session() as db:
        _link(db, list_type="Supplementary")
        done = _polls(db, [_row(current="D-1")], [_row(current="D-2")], [_row(current="D-2")])
        assert notifications.cases_completed(db, done) == 0
        assert db.scalar(select(Notification).where(Notification.category == "case_completed")) is None


def test_board_poll_records_progress_and_live_board_reports_pace(client, user_headers, fake_aphc):
    with db_session() as db:
        live_board.poll_display_board(db)
        assert db.scalar(select(BoardItemObservation)) is not None
    body = client.get("/api/v1/live-courts", headers=user_headers).json()
    assert all("minutes_per_item" in c for c in body["courts"])
