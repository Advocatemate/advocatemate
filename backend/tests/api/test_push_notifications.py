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


def _meta(m) -> dict:
    """The stored notification's data (stage, item, identity) for a sent push message."""
    with db_session() as db:
        return dict(db.get(Notification, __import__("uuid").UUID(m["data"]["notification_id"])).data or {})


def _favourite(headers, client, code: str, name: str) -> None:
    """Make ``code`` a favourite advocate of user one (advocate 12345), stored directly: no court lookup."""
    from app.models import Advocate, AdvocateProfile, FavouriteAdvocate

    with db_session() as db:
        user_id = db.scalar(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == "12345"))
        if db.get(Advocate, code) is None:
            db.add(Advocate(advocate_code=code, name=name, source="test"))
            db.flush()
        db.add(FavouriteAdvocate(user_id=user_id, advocate_code=code))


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
    # item 10: 8 ahead (within 10), 5 ahead, 3 ahead, 3 ahead again (no repeat), 2 ahead,
    # 1 ahead (no extra notice: "2 items ahead" was sent), reached
    assert _poll("D-1", "D-4", "D-6", "D-6", "D-7", "D-8", "D-10") == 10  # 5 steps x 2 users

    mine = [m for m in push.sent if m["tokens"] == ["one-phone-fcm-token-0001", "one-tablet-fcm-token-0002"]]
    theirs = [m for m in push.sent if m["tokens"] == ["two-phone-fcm-token-0003"]]
    assert len(mine) == 5 and len(theirs) == 5 and len(push.sent) == 10  # nothing to anyone else

    assert [m["title"] for m in mine] == ["Advocate ADVOCATE ONE"] * 4 + ["Case Reached"]
    assert [m["body"] for m in mine[:4]] == [
        f"Court 3, Item 10 (WP/11111/2026): {n} items ahead." for n in (8, 5, 3, 2)]
    assert "Advocate ADVOCATE ONE" in mine[4]["body"]
    assert [_meta(m)["stage"] for m in mine] == ["ahead10", "ahead5", "ahead3", "ahead2", "reached"]
    assert not any("1 item" in m["body"] or "next" in m["body"] for m in push.sent)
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


def test_sub_items_count_with_their_main_item_and_are_never_notified_alone(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(item="78", case="WP/11111/2026")
    _link(item="78.1", case="WP/22222/2026")
    _link(item="80.2", case="WP/33333/2026")  # a sub-item listed without its main item
    assert _poll("D-73", "D-75.1", "D-78.1") > 0
    titles = [m["title"] for m in push.sent]
    assert all("78.1" not in t and "80.2" not in t for t in titles)
    item78 = [m for m in push.sent if _meta(m)["item_no"] == "78"]
    # one notification per step for item 78 (not one for 78 and another for 78.1), both cases named
    assert [_meta(m)["stage"] for m in item78] == ["ahead5", "ahead2", "reached"]
    assert all("WP/11111/2026" in m["body"] and "WP/22222/2026" in m["body"] for m in item78)
    assert item78[-1]["title"] == "Case Reached" and "Item 78." in item78[-1]["body"]
    # 80.2 is counted from main item 80: 6 ahead at 73, 4 ahead at 75.1, 1 ahead at 78.1
    item80 = [m for m in push.sent if _meta(m)["item_no"] == "80"]
    assert [_meta(m)["stage"] for m in item80] == ["ahead10", "ahead5", "ahead2"]
    assert "Court 3, Item 80 " in item80[0]["body"] and "1 item ahead." in item80[2]["body"]


def test_board_jumps_never_leave_a_matter_without_its_alert(client, user_headers, push):
    """As seen on 23 Dec: the board went 60 -> 65 -> 66 for item 67, so 5, 3 and 2 ahead were never shown."""
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(item="67")
    _poll("D-56", "D-60", "D-65", "D-66", "D-67")
    assert [m["body"].split(": ")[-1] for m in push.sent[:2]] == ["10 items ahead.", "1 item ahead."]
    assert [_meta(m)["stage"] for m in push.sent] == ["ahead10", "ahead2", "reached"]  # one closing step, not two
    _link(item="90", case="WP/22222/2026")
    push.sent.clear()
    _poll("D-89")  # straight to the item before it
    assert [m["body"] for m in push.sent] == ["Court 3, Item 90 (WP/22222/2026): next to be called."]


def _live(*currents, kept=None, at=None):
    """The board as the live poll reads it: recorded first, then checked against every followed matter."""
    with db_session() as db:
        start = at or utcnow()
        for i, c in enumerate(currents):
            now, rows = start + timedelta(seconds=10 * i), [_row(current=c) | {"kept_back": kept}]
            board_progress.record_board(db, rows, now)
            matter_progress.check_board(db, rows, now)


def test_item_the_board_skipped_is_reported_once_as_passed(client, user_headers, push):
    """As seen on 23 Dec: 81 -> 88 left "2 items ahead" on the phone for item 84."""
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(item="84")
    _live("D-81", "D-88")
    assert [_meta(m)["stage"] for m in push.sent if _meta(m)["stage"] != "session_started"] == ["ahead2"]  # one reading
    _live("D-88", "D-88", "D-90")
    last = push.sent[-1]
    assert [_meta(m)["stage"] for m in push.sent].count("passed") == 1
    assert (last["title"], last["body"]) == (
        "Advocate ADVOCATE ONE", "Court 3, Item 84 (WP/11111/2026) was passed. The board is now at Item 88 and did "
        "not show Item 84. It may be called later; please check with the court.")
    assert last["tag"] == f"m:{passed_over.court_date().isoformat()}:3:D-84"  # replaces "2 items ahead"
    _live("D-84")  # the court comes back to it
    assert _meta(push.sent[-1])["stage"] == "reached"


def test_passed_is_not_sent_for_shown_items_or_old_jumps_and_says_when_kept_back(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(item="10")
    _link(item="20", case="WP/22222/2026")
    _live("D-10", "D-15", "D-15")  # 10 was shown
    start = utcnow()
    assert "passed" not in [_meta(m)["stage"] for m in push.sent]
    _live("D-25", "D-25", kept="20", at=start)
    assert push.sent[-1]["body"].endswith("The court has kept it back.")
    _link(item="22", case="WP/33333/2026")  # followed only after the board had gone by
    push.sent.clear()
    _live("D-26", "D-26", at=start + timedelta(minutes=11))
    assert "passed" not in [_meta(m)["stage"] for m in push.sent]


def test_saved_case_alert_names_the_counsel_in_the_list(client, user_headers, push):
    from app.models import AdvocateProfile, CauseList, CauseListItem, FavouriteCase

    _device(client, user_headers, "one-phone-fcm-token-0001")
    with db_session() as db:
        case = get_or_create_case(db, CaseIdentity.parse("WP/77777/2026"))
        user_id = db.scalar(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == "12345"))
        db.add(FavouriteCase(user_id=user_id, case_id=case.id))
        cl = CauseList(list_type="D", list_date=passed_over.court_date(), court_no="3", item_count=1)
        db.add(cl)
        db.flush()
        db.add(CauseListItem(cause_list_id=cl.id, sequence=1, item_no="30", case_id=case.id,
                             case_display="WP/77777/2026", petitioner_advocates=["ADVOCATE X", "ADVOCATE Y"],
                             respondent_advocates=["GP FOR REVENUE"]))
    _poll("D-24")
    assert [(m["title"], m["body"]) for m in push.sent] == [
        ("Advocate ADVOCATE X, ADVOCATE Y +1 more", "Court 3, Item 30 (WP/77777/2026): 5 items ahead.")]


def test_push_refused_for_a_moment_is_tried_again(monkeypatch):
    class UnregisteredError(Exception):
        pass

    class Reply:
        def __init__(self, exc=None):
            self.success, self.exception = exc is None, exc

    calls = []

    class Messaging:
        def __getattr__(self, name):
            return lambda **kw: type("M", (), kw)()

        def send_each_for_multicast(self, msg):
            calls.append(list(msg.tokens))
            first = {"good": Reply(), "gone": Reply(UnregisteredError()), "busy": Reply(RuntimeError())}
            return type("R", (), {"responses": [first[t] if len(calls) == 1 else Reply() for t in msg.tokens]})()

    s = notifications.PushSender()
    s.enabled = True
    monkeypatch.setattr(s, "_messaging", lambda: Messaging())
    assert s.send(["good", "gone", "busy"], "t", "b", {}) == (2, ["gone"])
    assert calls == [["good", "gone", "busy"], ["busy"]]  # only the refused phone, never a second copy


def test_two_advocates_on_one_item_are_two_matters(client, user_headers, push):
    """Clashing matters: same court and item, different advocates - each is notified, neither skipped."""
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _favourite(user_headers, client, "22222", "ADVOCATE B")
    _favourite(user_headers, client, "33333", "ADVOCATE C")
    _link(code="22222", item="20", case="WP/44444/2026")
    _link(code="33333", item="20", case="WP/55555/2026")
    _poll("D-17")  # 2 items ahead
    _poll("D-17")  # nothing new
    ahead = [m for m in push.sent if _meta(m).get("stage") == "ahead2"]
    assert len(ahead) == 2
    assert {_meta(m)["identity"] for m in ahead} == {"adv:22222", "adv:33333"}
    assert {"WP/44444/2026" in m["body"] or "WP/55555/2026" in m["body"] for m in ahead} == {True}
    assert len({m["tag"] for m in ahead}) == 2  # neither replaces the other on the phone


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
    _poll("D-7")
    assert all(m["tokens"] != ["two-phone-fcm-token-0003"] for m in push.sent)  # no push for user two
    with db_session() as db:
        n = db.scalar(select(Notification).where(Notification.category == "favourite_progress"))
        assert (n.delivery_status, n.delivery_error) == ("skipped", "preference_off")  # still in history


def test_invalid_device_token_is_revoked(client, two_users, push):
    push.invalid = {"one-tablet-fcm-token-0002"}
    _poll("D-7")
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
    assert "Court 3 Item 10 (ADVOCATE ONE, WP/11111/2026)" in clash[0]["body"]
    assert "Court 5 Item 20 (Bail)" in clash[0]["body"]
    assert clash[0]["data"]["deep_link"] == "advocatemate://live"


def test_clash_warns_from_five_items_ahead_and_at_each_step(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(court="3", item="20")
    assert client.post("/api/v1/custom-alerts", headers=user_headers,
                       json={"court_no": "5", "item_no": "20", "label": "Bail"}).status_code == 201

    def clashes(now):
        push.sent.clear()
        with db_session() as db:
            matter_progress.check_board(db, [_row(court="3", current=f"D-{now}"), _row(court="5", current="D-19")])
        return [m for m in push.sent if m["data"]["category"] == "matter_clash"]

    assert clashes(13) == []  # 6 items ahead
    first = clashes(14)
    assert len(first) == 1 and "5 items ahead" in first[0]["body"] and "Both are within 5 items." in first[0]["body"]
    assert clashes(14) == []
    later = [clashes(n) for n in (15, 16, 17, 18, 19, 20)]
    assert [len(x) for x in later] == [1, 1, 1, 1, 0, 0]  # 4, 3, 2 and 1 ahead: five notices in all
    assert "Both are next or being heard now." in later[3][0]["body"]
    assert {x[0]["tag"] for x in later[:4]} == {first[0]["tag"]}  # each replaces the last on the phone


def test_clash_between_two_advocates_names_both(client, user_headers, push):
    _device(client, user_headers, "one-phone-fcm-token-0001")
    _favourite(user_headers, client, "22222", "ADVOCATE B")
    _favourite(user_headers, client, "33333", "ADVOCATE C")
    _link(code="22222", court="3", item="10", case="WP/44444/2026")
    _link(code="33333", court="5", item="20", case="WP/55555/2026")
    with db_session() as db:
        matter_progress.check_board(db, [_row(court="3", current="D-10"), _row(court="5", current="D-19")])
    clash = [m for m in push.sent if m["data"]["category"] == "matter_clash"]
    assert len(clash) == 1
    assert "WP/44444/2026" in clash[0]["body"] and "WP/55555/2026" in clash[0]["body"]


def test_session_started_once_per_court_for_every_follower(client, two_users, push):
    one, two, _ = two_users
    with db_session() as db:
        matter_progress.check_board(db, [_row(current=None, state="session_started")])
        board_progress.record_board(db, [_row(current="D-1")])  # the court's first item today
        matter_progress.check_board(db, [_row(current="D-1")])
        matter_progress.check_board(db, [_row(current="D-2")])
    started = [m for m in push.sent if _meta(m).get("stage") == "session_started"]
    assert len(started) == 2  # user one (own matter) and user two (favourite), once each
    assert {m["title"] for m in started} == {"Court 3 · Session started"}
    assert all("Item 10 (ADVOCATE ONE)" in m["body"] for m in started)
    mine = [m for m in started if m["tokens"] == ["one-phone-fcm-token-0001", "one-tablet-fcm-token-0002"]]
    assert len(mine) == 1


def test_no_session_started_for_a_court_without_tracked_matters(client, two_users, push):
    with db_session() as db:
        matter_progress.check_board(db, [_row(court="9", current=None, state="session_started")])
    assert not [m for m in push.sent if _meta(m).get("stage") == "session_started"]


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


def test_new_matter_found_uses_the_pop_up_channel_for_own_and_favourite(client, two_users, push):
    listing = {"advocate_name": "ADVOCATE ONE", "courts": [{"court_no": "3", "cases": [
        {"case_number": "WP/88888/2026", "item_no": "12", "list_type": "Daily"}]}]}
    with db_session() as db:
        assert notifications.new_matters_found(db, "12345", passed_over.court_date(), listing) == 2
        assert notifications.new_matters_found(db, "12345", passed_over.court_date(), listing) == 0
    assert {m["data"]["category"] for m in push.sent} == {"case_update", "favourite_advocate"}
    assert {m["channel"] for m in push.sent} == {notifications.LIVE_CHANNEL}


def _details_ready(case: str, succeeded: bool = True) -> None:
    from app.models import AdvocateProfile, LexikaCaseStatusEnrichmentJob

    with db_session() as db:
        c = get_or_create_case(db, CaseIdentity.parse(case))
        user_id = db.scalar(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == "12345"))
        job = LexikaCaseStatusEnrichmentJob(case_id=c.id, status="succeeded" if succeeded else "failed",
                                            requested_by_user_id=user_id)
        db.add(job)
        db.flush()
        ids = c.id, job.id
    notifications.enrichment_finished(*ids, succeeded)


def test_case_details_notice_names_the_followed_advocate(client, user_headers, push):
    from app.models import Advocate

    _device(client, user_headers, "one-phone-fcm-token-0001")
    _link(case="WP/11111/2026")
    _link(code="55555", case="WP/11111/2026")  # on the case, but not followed by this user
    with db_session() as db:
        db.add(Advocate(advocate_code="55555", name="NOT FOLLOWED", source="test"))
        name = db.get(Advocate, "12345").name
    _details_ready("WP/11111/2026")
    _details_ready("WP/11111/2026", succeeded=False)
    assert [(m["title"], m["body"]) for m in push.sent] == [
        ("Case details updated", f"Advocate {name}: Latest details for WP/11111/2026 are now available."),
        ("Case details could not be updated", f"Advocate {name}: We could not retrieve details for WP/11111/2026. "
                                              "Showing saved information.")]


def test_case_details_notice_falls_back_to_the_list_then_the_case_status(client, user_headers, push):
    from app.models import CauseList, CauseListItem, LexikaCaseStatusCache

    _device(client, user_headers, "one-phone-fcm-token-0001")
    with db_session() as db:
        case = get_or_create_case(db, CaseIdentity.parse("WP/77777/2026"))
        db.add(LexikaCaseStatusCache(case_id=case.id, compact_key=case.compact_key, petitioner_advocate="STATUS ADV",
                                     client_version="t", parser_version="t"))
    _details_ready("WP/77777/2026")
    with db_session() as db:
        case = get_or_create_case(db, CaseIdentity.parse("WP/77777/2026"))
        for days, who in ((1, "OLD LIST ADV"), (0, "LIST ADV")):
            cl = CauseList(list_type="D", list_date=passed_over.court_date() - timedelta(days=days), court_no="3",
                           item_count=1)
            db.add(cl)
            db.flush()
            db.add(CauseListItem(cause_list_id=cl.id, sequence=1, item_no="30", case_id=case.id,
                                 case_display="WP/77777/2026", petitioner_advocates=[who], respondent_advocates=[]))
    _details_ready("WP/77777/2026")
    _details_ready("WP/66666/2026")  # nothing known: no empty "Advocate"
    assert [m["body"] for m in push.sent] == [
        "Advocate STATUS ADV: Latest details for WP/77777/2026 are now available.",
        "Advocate LIST ADV: Latest details for WP/77777/2026 are now available.",
        "Latest details for WP/66666/2026 are now available."]
