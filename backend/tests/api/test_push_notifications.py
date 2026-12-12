"""Push notifications end to end on the backend: board events -> notifications -> FCM messages per device.

FCM itself is replaced by a recording sender; everything up to the multicast call is the real code.
"""

from datetime import timedelta

import pytest
from sqlalchemy import select

from app.db.base import utcnow
from app.db.session import db_session
from app.models import AdvocateCaseLink, DeviceToken, Notification
from app.services import board_progress, matter_progress, notifications, passed_over
from app.services.cases import get_or_create_case
from app.utils.case_identity import CaseIdentity
from tests.conftest import auth, login


class RecordingSender:
    enabled = True

    def __init__(self):
        self.sent: list[dict] = []
        self.invalid: set[str] = set()

    def send(self, tokens, title, body, data, *, channel, tag=None, thread=None):
        self.sent.append({"tokens": sorted(tokens), "title": title, "body": body, "data": data, "channel": channel,
                          "tag": tag, "thread": thread})
        bad = [t for t in tokens if t in self.invalid]
        return len(tokens) - len(bad), bad


@pytest.fixture
def push(monkeypatch):
    s = RecordingSender()
    monkeypatch.setattr(notifications, "_sender", s)
    return s


def _device(client, headers, token):
    r = client.post("/api/v1/devices", headers=headers, json={"token": token, "platform": "android", "locale": "en"})
    assert r.status_code == 201, r.text


def _row(court="3", current="D-4", state="in_progress"):
    return {"court_no": court, "state": state, "current_item": current, "kept_back": None, "pending_serials": [],
            "coram": None}


def _link(code="12345", court="3", item="10", case="WP/11111/2026", list_type="Daily"):
    with db_session() as db:
        c = get_or_create_case(db, CaseIdentity.parse(case))
        db.add(AdvocateCaseLink(advocate_code=code, case_id=c.id, list_date=passed_over.court_date(), court_no=court,
                                item_no=item, list_type=list_type, source="test"))
        return c.id


def _poll(*currents, court="3"):
    with db_session() as db:
        return sum(matter_progress.check_board(db, [_row(court=court, current=c)]) for c in currents)


@pytest.fixture
def two_users(client, user_headers, push):
    """User one (advocate 12345, two phones) and user two (advocate 67890, favourites 12345, one phone)."""
    two = auth(login(client, code="67890", email="adv.two@example.com"))
    assert client.post("/api/v1/favourites/advocates", headers=two, json={"advocate_code": "12345"}).status_code == 201
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _device(client, user_headers, "one-tablet-fcm-token-0002")
    _device(client, two, "two-phone-fcm-token-0003")
    case_id = _link()
    return user_headers, two, case_id


def test_progress_steps_sent_once_each_to_the_right_users_and_devices(client, two_users, push):
    one, two, case_id = two_users
    # item 10: 5 ahead, 3 ahead, 3 ahead again (no repeat), 2 ahead, next, reached
    assert _poll("D-4", "D-6", "D-6", "D-7", "D-9", "D-10") == 10  # 5 steps x 2 users

    mine = [m for m in push.sent if m["tokens"] == ["one-phone-fcm-token-0001", "one-tablet-fcm-token-0002"]]
    theirs = [m for m in push.sent if m["tokens"] == ["two-phone-fcm-token-0003"]]
    assert len(mine) == 5 and len(theirs) == 5 and len(push.sent) == 10  # nothing to anyone else

    assert [m["title"] for m in mine] == ["Court 3 · Item 10"] * 4 + ["Case Reached"]
    assert [m["body"].split(" ahead")[0] for m in mine[:3]] == ["5 items", "3 items", "2 items"]
    assert mine[3]["body"].startswith("Your case is coming up next.")
    assert "has been reached in Court 3, Item 10" in mine[4]["body"] and "WP/11111/2026" in mine[4]["body"]
    assert {m["data"]["category"] for m in mine} == {"case_progress"}
    assert mine[0]["data"]["deep_link"] == f"advocatemate://cases/{case_id}"

    assert {m["title"] for m in theirs} == {"Advocate ADVOCATE ONE"}
    assert "Your favourite advocate's case has been reached in Court 3, Item 10" in theirs[-1]["body"]
    assert {m["data"]["category"] for m in theirs} == {"favourite_progress"}

    # one tag per matter: each step replaces the last on the device; live channel for banners
    assert {m["tag"] for m in push.sent} == {f"m:{passed_over.court_date().isoformat()}:3:D-10"}
    assert {m["channel"] for m in push.sent} == {notifications.LIVE_CHANNEL}
    # the in-app history has them too
    items = client.get("/api/v1/notifications", headers=one).json()["items"]
    assert sum(1 for n in items if n["category"] == "case_progress") == 5


def test_case_completed_replaces_the_progress_notification(client, two_users, push):
    _poll("D-10")
    with db_session() as db:
        done = []
        for i, cur in enumerate(["D-10", "D-11", "D-11"]):
            done += board_progress.record_board(db, [_row(current=cur)], observed_at=utcnow() + timedelta(minutes=i))
        notifications.cases_completed(db, done)
    completed = [m for m in push.sent if m["title"] == "Case Completed"]
    assert len(completed) == 2  # user one (own) and user two (favourite)
    assert {m["tag"] for m in completed} == {f"m:{passed_over.court_date().isoformat()}:3:D-10"}


def test_preferences_switch_categories_off_without_losing_history(client, two_users, push):
    one, two, _ = two_users
    prefs = client.get("/api/v1/notifications/preferences", headers=two).json()
    assert prefs["case_completion"] is True and prefs["matter_clash"] is True
    prefs["favourite_advocates"] = False
    assert client.put("/api/v1/notifications/preferences", headers=two, json=prefs).status_code == 200
    _poll("D-9")
    assert all(m["tokens"] != ["two-phone-fcm-token-0003"] for m in push.sent)  # no push for user two
    with db_session() as db:
        n = db.scalar(select(Notification).where(Notification.category == "favourite_progress"))
        assert (n.delivery_status, n.delivery_error) == ("skipped", "preference_off")  # still in history


def test_invalid_device_token_is_revoked(client, two_users, push):
    push.invalid = {"one-tablet-fcm-token-0002"}
    _poll("D-9")
    with db_session() as db:
        tok = db.scalar(select(DeviceToken).where(DeviceToken.token == "one-tablet-fcm-token-0002"))
        assert tok.revoked_at is not None
    push.sent.clear()
    _poll("D-10")
    assert ["one-phone-fcm-token-0001"] in [m["tokens"] for m in push.sent]  # later pushes skip the revoked token


def test_weekly_list_and_far_away_items_are_quiet(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(item="40", case="WP/22222/2026")
    _link(item="12", case="WP/33333/2026", list_type="Weekly")
    assert _poll("D-11") == 0  # weekly item 12 is not on the board; item 40 is 28 ahead


def test_possible_matter_clash_once(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(court="3", item="10")
    assert client.post("/api/v1/custom-alerts", headers=user_headers,
                       json={"court_no": "5", "item_no": "20", "label": "Bail"}).status_code == 201
    with db_session() as db:
        rows = [_row(court="3", current="D-9"), _row(court="5", current="D-20")]
        matter_progress.check_board(db, rows)
        matter_progress.check_board(db, rows)
    clash = [m for m in push.sent if m["data"]["category"] == "matter_clash"]
    assert len(clash) == 1
    assert clash[0]["title"] == "Possible Matter Clash"
    assert "Court 3 Item 10" in clash[0]["body"] and "Court 5 Item 20 (Bail)" in clash[0]["body"]
    assert clash[0]["data"]["deep_link"] == "advocatemate://live"


def test_court_started_for_a_favourite_advocate(client, two_users, push):
    _, two, _ = two_users
    with db_session() as db:
        board_progress.record_board(db, [_row(current="D-1")])  # the court's first item today
        matter_progress.check_board(db, [_row(current="D-1")])
    started = [m for m in push.sent if m["tokens"] == ["two-phone-fcm-token-0003"] and "has started" in m["body"]]
    assert len(started) == 1 and "Court 3 has started (now at D-1)" in started[0]["body"]


def test_publication_notice_uses_the_updates_channel(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    from datetime import date

    with db_session() as db:
        notifications.publication_changes(db, date(2026, 12, 4), [("1", None, "UPLOADED")])
    m = next(m for m in push.sent if m["title"] == "Cause list published")
    assert m["channel"] == notifications.UPDATES_CHANNEL and m["tag"] is None


def test_same_new_token_sent_twice_at_once_is_one_device_not_an_error(client, monkeypatch):
    """The app can send its push sign-up twice at the same moment; the second must not fail."""
    from sqlalchemy.orm import Session

    headers = auth(login(client))
    token = "race-token-" + "x" * 40
    # Play the race: the other request inserted the row just after this one looked and found none.
    real_scalar = Session.scalar
    state = {"first": True}

    def scalar(self, stmt, *a, **kw):
        if state["first"] and "device_tokens" in str(stmt):
            state["first"] = False
            r0 = client.post("/api/v1/devices", headers=headers, json={"token": token, "platform": "android"})
            assert r0.status_code == 201, r0.text
            return None
        return real_scalar(self, stmt, *a, **kw)

    monkeypatch.setattr(Session, "scalar", scalar)
    r = client.post("/api/v1/devices", headers=headers, json={"token": token, "platform": "android", "locale": "en"})
    monkeypatch.undo()
    assert r.status_code == 201, r.text
    with db_session() as db:
        rows = db.scalars(select(DeviceToken).where(DeviceToken.token == token)).all()
        assert len(rows) == 1 and rows[0].locale == "en" and str(rows[0].id) == r.json()["id"]
