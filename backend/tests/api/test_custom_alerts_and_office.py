"""Custom alerts (API + board-driven notifications), completed items on the live board, and the Office PDF."""

from datetime import date, timedelta

from sqlalchemy import select

from app.db.base import utcnow
from app.db.session import db_session
from app.models import Notification
from app.services import board_progress, custom_alerts, office_report, passed_over
from tests.conftest import auth, login


def _row(court="5", current="D-30", kept=None, state="in_progress"):
    return {"court_no": court, "state": state, "current_item": current, "kept_back": kept,
            "pending_serials": [], "coram": None}


def test_custom_alert_crud_validation_and_isolation(client, user_headers):
    r = client.post("/api/v1/custom-alerts", headers=user_headers,
                    json={"court_no": "5", "item_no": "D-036", "label": "Bail matter"})
    assert r.status_code == 201, r.text
    a = r.json()
    assert (a["court_no"], a["list_prefix"], a["item_no"], a["label"]) == ("5", "D", "36", "Bail matter")
    assert a["list_date"] == passed_over.court_date().isoformat()
    # same court + item again
    assert client.post("/api/v1/custom-alerts", headers=user_headers,
                       json={"court_no": "5", "item_no": "36"}).status_code == 409
    for bad in ({"court_no": "5", "item_no": "36 cases"}, {"court_no": "five", "item_no": "36"},
                {"court_no": "5", "item_no": "0"}, {"court_no": "5", "item_no": "36", "label": "x" * 81},
                {"court_no": "5", "item_no": "36", "list_date": (date.today() - timedelta(days=3)).isoformat()}):
        assert client.post("/api/v1/custom-alerts", headers=user_headers, json=bad).status_code == 422, bad
    assert client.post("/api/v1/custom-alerts", headers=user_headers,
                       json={"court_no": "12", "item_no": "S-3"}).json()["list_prefix"] == "S"
    assert len(client.get("/api/v1/custom-alerts", headers=user_headers).json()) == 2
    # a coming hearing date is kept and listed under that date
    tomorrow = (passed_over.court_date() + timedelta(days=1)).isoformat()
    r = client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "36", "list_date": tomorrow})
    assert r.status_code == 201 and r.json()["list_date"] == tomorrow
    assert len(client.get(f"/api/v1/custom-alerts?date={tomorrow}", headers=user_headers).json()) == 1

    other = auth(login(client, code="67890", email="adv.two@example.com"))
    assert client.get("/api/v1/custom-alerts", headers=other).json() == []
    assert client.delete(f"/api/v1/custom-alerts/{a['id']}", headers=other).status_code == 404
    assert client.delete(f"/api/v1/custom-alerts/{a['id']}", headers=user_headers).status_code == 204
    assert len(client.get("/api/v1/custom-alerts", headers=user_headers).json()) == 1


def test_items_ahead():
    assert custom_alerts.items_ahead(("D", "30"), "D", "36") == 5
    assert custom_alerts.items_ahead(("D", "36"), "D", "36") == 0
    assert custom_alerts.items_ahead(("D", "24"), "D", "24.1") == 0
    assert custom_alerts.items_ahead(("D", "40"), "D", "36") is None  # passed
    assert custom_alerts.items_ahead(("S", "3"), "D", "36") is None  # other list
    assert custom_alerts.items_ahead(None, "D", "36") is None


def test_alert_notifies_at_10_5_3_2_and_reached_once_each(client, user_headers):
    client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "36"})
    with db_session() as db:
        assert custom_alerts.check_board(db, [_row(current="D-20")]) == 0  # 15 ahead: nothing yet
        assert custom_alerts.check_board(db, [_row(current="D-26")]) == 1  # 9 ahead: within 10
        assert custom_alerts.check_board(db, [_row(current="D-30")]) == 1  # 5 ahead
        assert custom_alerts.check_board(db, [_row(current="D-31")]) == 0  # 4 ahead: still the same stage
        assert custom_alerts.check_board(db, [_row(current="D-32")]) == 1  # 3 ahead
        assert custom_alerts.check_board(db, [_row(current="D-33")]) == 1  # 2 ahead
        assert custom_alerts.check_board(db, [_row(current="D-34")]) == 0  # 1 ahead: "2 items ahead" was already sent
        assert custom_alerts.check_board(db, [_row(current="D-36")]) == 1  # reached
        assert custom_alerts.check_board(db, [_row(current="D-36")]) == 0
        assert custom_alerts.check_board(db, [_row(current="S-36")]) == 0  # supplementary list: not this item
    items = client.get("/api/v1/notifications", headers=user_headers).json()["items"]
    alerts = [n for n in items if n["category"] == "custom_alert"]
    assert [n["body"] for n in reversed(alerts)] == ["9 items ahead", "5 items ahead", "3 items ahead",
                                                     "2 items ahead", "Your item has been reached"]
    assert alerts[0]["title"] == "Court 5 · Item 36" and alerts[0]["deep_link"] == "advocatemate://live"


def test_alert_says_when_the_board_skipped_the_item(client, user_headers):
    from app.db.base import utcnow
    from app.services import board_progress

    client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "36"})
    with db_session() as db:
        for i, sent in enumerate((0, 1, 0)):
            rows = [_row(current="D-40")]
            board_progress.record_board(db, rows, utcnow() + timedelta(seconds=i))
            assert custom_alerts.check_board(db, rows) == sent
    n = client.get("/api/v1/notifications", headers=user_headers).json()["items"][0]
    assert n["title"] == "Court 5 · Item 36" and n["body"].startswith("Your item was passed. The board is now at Item 40")


def test_alert_on_a_sub_item_is_reported_with_its_main_item(client, user_headers):
    client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "75.1"})
    with db_session() as db:
        assert custom_alerts.check_board(db, [_row(current="D-72")]) == 1  # main items 73, 74 between: 2 ahead
        assert custom_alerts.check_board(db, [_row(current="D-75")]) == 1  # main item 75 reached
        assert custom_alerts.check_board(db, [_row(current="D-75.1")]) == 0  # same matter, already reached
    items = client.get("/api/v1/notifications", headers=user_headers).json()["items"]
    titles = {n["title"] for n in items if n["category"] == "custom_alert"}
    assert titles == {"Court 5 · Item 75"}


def test_alert_carries_the_listed_case_details(client, user_headers):
    from app.models import AdvocateCaseLink, CauseList, CauseListItem
    from app.services.cases import get_or_create_case
    from app.utils.case_identity import CaseIdentity

    d = passed_over.court_date()
    with db_session() as db:
        case = get_or_create_case(db, CaseIdentity.parse("WP/12345/2026"))
        cl = CauseList(list_type="D", list_date=d, court_no="5", bench="THE HONOURABLE SRI JUSTICE A",
                       item_count=2)
        db.add(cl)
        db.flush()
        db.add(CauseListItem(cause_list_id=cl.id, sequence=1, item_no="36", case_id=case.id,
                             case_display="WP/12345/2026", petitioner="RAMA RAO", respondent="STATE OF AP",
                             petitioner_advocates=["ADVOCATE ONE"], respondent_advocates=["GP FOR REVENUE"]))
        db.add(CauseListItem(cause_list_id=cl.id, sequence=2, item_no="37", case_display="WP/99999/2026"))
        db.add(AdvocateCaseLink(advocate_code="12345", case_id=case.id, list_date=d, court_no="5", item_no="36",
                                list_type="Daily", source="test"))
    r = client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "36"})
    assert r.status_code == 201, r.text
    with db_session() as db:
        assert custom_alerts.check_board(db, [_row(current="D-30")]) == 1
    n = client.get("/api/v1/notifications", headers=user_headers).json()["items"][0]
    assert (n["title"], n["body"]) == ("Advocate ADVOCATE ONE", "Court 5 · Item 36: 5 items ahead")
    a = client.get("/api/v1/custom-alerts", headers=user_headers).json()[0]
    assert a["bench"] == "THE HONOURABLE SRI JUSTICE A" and a["cause_list_synced"] is True
    assert len(a["cases"]) == 1  # item 37 is another item
    c = a["cases"][0]
    assert (c["case_number"], c["petitioner"], c["respondent"]) == ("WP/12345/2026", "RAMA RAO", "STATE OF AP")
    assert c["case_id"] == str(case.id) and c["tracked_advocates"] == ["ADVOCATE ONE"]


def test_alert_for_a_court_not_in_session_is_silent(client, user_headers):
    client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "2"})
    with db_session() as db:
        assert custom_alerts.check_board(db, [_row(current=None, state="not_in_session")]) == 0
        assert db.scalar(select(Notification).where(Notification.category == "custom_alert")) is None


def test_live_board_lists_completed_items(client, user_headers):
    t = utcnow()
    with db_session() as db:
        for i, cur in enumerate(["D-1", "D-2", "D-2"]):
            board_progress.record_board(db, [_row(court="3", current=cur)], observed_at=t + timedelta(minutes=i))
        assert board_progress.completed_items(db) == {"3": ["D-1"]}


def test_office_pdf(client, user_headers):
    assert client.post("/api/v1/favourites/advocates", headers=user_headers,
                       json={"advocate_code": "12345"}).status_code == 201
    r = client.get("/api/v1/office/report.pdf?date=2026-11-18", headers=user_headers)
    assert r.status_code == 200, r.text
    assert r.headers["content-type"] == "application/pdf" and r.content.startswith(b"%PDF")
    assert r.headers["x-document-official"] == "false"
    assert "office-report-2026-11-18" in r.headers["content-disposition"]
    assert client.get("/api/v1/office/report.pdf").status_code == 401


def test_office_report_contents(client, user_headers):
    client.post("/api/v1/favourites/advocates", headers=user_headers, json={"advocate_code": "12345"})
    client.post("/api/v1/favourites/advocates", headers=user_headers, json={"advocate_code": "67890"})
    me = client.get("/api/v1/auth/me", headers=user_headers).json()
    with db_session() as db:
        import uuid

        rep = office_report.build(db, uuid.UUID(me["user_id"]), date(2026, 11, 18))
    # Fixture list: 1 (Court 3), 28.1 (Court 1), 59 (Court 18) - sorted by item across courts.
    assert [(m["court_no"], m["item_no"]) for m in rep["matters"]] == [("3", "1"), ("1", "28.1"), ("18", "59")]
    assert rep["matters"][0]["advocates"] == ["ADVOCATE ONE"]
    assert rep["matters"][0]["status"] == "Not live (not today)"
    two = next(a for a in rep["advocates"] if a["code"] == "67890")
    assert two["matters"] is None and "not yet available" in two["note"]
    assert office_report.render(rep).startswith(b"%PDF")


def test_one_advocates_cause_list_pdf(client, user_headers):
    """The "Cause List PDF" of one advocate (own code or a favourite): only that advocate, no custom alerts."""
    client.post("/api/v1/favourites/advocates", headers=user_headers, json={"advocate_code": "67890"})
    me = client.get("/api/v1/auth/me", headers=user_headers).json()
    with db_session() as db:
        import uuid

        rep = office_report.build(db, uuid.UUID(me["user_id"]), date(2026, 11, 18), "12345")
    assert [a["code"] for a in rep["advocates"]] == ["12345"] and rep["advocate"] == "ADVOCATE ONE"
    assert len(rep["matters"]) == 3 and rep["alerts"] == []
    r = client.get("/api/v1/office/report.pdf?date=2026-11-18&advocate=12345", headers=user_headers)
    assert r.status_code == 200 and r.content.startswith(b"%PDF")
    assert client.get("/api/v1/office/report.pdf?advocate=12ab", headers=user_headers).status_code == 422
