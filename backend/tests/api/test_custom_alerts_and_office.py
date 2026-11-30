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


def test_alert_notifies_within_5_within_2_and_reached_once_each(client, user_headers):
    client.post("/api/v1/custom-alerts", headers=user_headers, json={"court_no": "5", "item_no": "36"})
    with db_session() as db:
        assert custom_alerts.check_board(db, [_row(current="D-20")]) == 0  # 15 ahead: nothing yet
        assert custom_alerts.check_board(db, [_row(current="D-30")]) == 1  # 5 ahead
        assert custom_alerts.check_board(db, [_row(current="D-31")]) == 0  # still the same stage
        assert custom_alerts.check_board(db, [_row(current="D-34")]) == 1  # 1 ahead
        assert custom_alerts.check_board(db, [_row(current="D-36")]) == 1  # reached
        assert custom_alerts.check_board(db, [_row(current="D-36")]) == 0
        assert custom_alerts.check_board(db, [_row(current="S-36")]) == 0  # supplementary list: not this item
    items = client.get("/api/v1/notifications", headers=user_headers).json()["items"]
    alerts = [n for n in items if n["category"] == "custom_alert"]
    assert [n["body"] for n in reversed(alerts)] == ["5 items ahead", "1 item ahead", "Your item has been reached"]
    assert alerts[0]["title"] == "Court 5 · Item 36" and alerts[0]["deep_link"] == "advocatemate://live"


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
