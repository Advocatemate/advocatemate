from datetime import timedelta

from sqlalchemy import update

from app.db.base import utcnow
from app.db.session import db_session
from app.models import SourceCache
from app.services import live_board


def test_live_board_unavailable_before_first_poll(client, user_headers):
    r = client.get("/api/v1/live-courts", headers=user_headers)
    assert r.status_code == 503 and r.json()["error"]["code"] == "board_unavailable"


def test_live_board_after_backend_poll(client, user_headers, fake_aphc):
    with db_session() as db:
        live_board.poll_display_board(db)
    r = client.get("/api/v1/live-courts", headers=user_headers).json()
    assert r["is_current"] is True and r["stale"] is False
    assert [c["court_no"] for c in r["courts"]][:3] == ["1", "3", "7"]
    one = client.get("/api/v1/live-courts?court_no=1", headers=user_headers).json()["courts"]
    assert one == [{"court_no": "1", "state": "in_progress", "current_item": "D-52", "kept_back": "1",
                    "pending_serials": ["1", "37"], "coram": "DB-I", "minutes_per_item": None,
                    "completed_items": []}]
    # mobile reads never trigger upstream polling
    polls = sum(1 for c in fake_aphc.calls if c[0] == "display")
    client.get("/api/v1/live-courts", headers=user_headers)
    assert sum(1 for c in fake_aphc.calls if c[0] == "display") == polls


def test_old_board_is_flagged_stale_never_current(client, user_headers, engine):
    with db_session() as db:
        live_board.poll_display_board(db)
    with engine.begin() as c:
        c.execute(update(SourceCache).values(fetched_at=utcnow() - timedelta(minutes=30)))
    r = client.get("/api/v1/live-courts", headers=user_headers).json()
    assert r["stale"] is True and r["is_current"] is False and "NOT the current" in r["note"]


def test_publication_status_and_court_pdf(client, user_headers, fake_aphc):
    r = client.get("/api/v1/cause-list/status", headers=user_headers)
    assert r.status_code == 200
    body = r.json()
    assert body["list_date"] == "2026-11-18" and body["summary"] == {"UPLOADED": 2, "ON LEAVE": 1}
    m = body["monitoring"]  # fixture board: courts 1, 3 uploaded; one court on leave; configured 1-35
    assert (m["configured_courts"], m["observed"], m["uploaded"], m["not_sitting"], m["pending"]) == (35, 3, 2, 1, 0)
    assert m["not_observed"] == 32 and "1" not in m["not_observed_courts"] and "35" in m["not_observed_courts"]
    assert m["observed"] == m["uploaded"] + m["pending"] + m["not_sitting"]
    assert m["configured_courts"] == m["observed"] + m["not_observed"]
    assert "FAKEPC1" not in r.text
    pdf = client.get("/api/v1/cause-list/court/1/pdf?date=2026-11-18", headers=user_headers)
    assert pdf.status_code == 200 and pdf.headers["x-document-official"] == "true"
    assert ("pdf", "/Hcdbs/upload/court1_20261118.pdf") in fake_aphc.calls
    none = client.get("/api/v1/cause-list/court/17/pdf?date=2026-11-18", headers=user_headers)
    assert none.status_code == 404 and none.json()["error"]["code"] == "pdf_unavailable"


def test_weekly_pdf_proxied_and_cached(client, user_headers, fake_aphc):
    r = client.get("/api/v1/cause-list/weekly.pdf", headers=user_headers)
    assert r.status_code == 200 and r.content.startswith(b"%PDF")
    assert r.headers["x-source-url"].endswith("/Hcdbs/upload/weeklylist.pdf")
    client.get("/api/v1/cause-list/weekly.pdf", headers=user_headers)
    assert sum(1 for c in fake_aphc.calls if c[0] == "pdf") == 1


def test_admin_routes_are_role_protected(client, user_headers, admin_headers):
    for path in ("/api/v1/admin/dashboard", "/api/v1/admin/sync-status", "/api/v1/admin/jobs",
                 "/api/v1/admin/source-health", "/api/v1/admin/audit"):
        assert client.get(path, headers=user_headers).status_code == 403, path
        r = client.get(path, headers=admin_headers)
        assert r.status_code == 200, (path, r.text)
    dash = client.get("/api/v1/admin/dashboard", headers=admin_headers).json()
    assert dash["users"]["advocates"] == 2
    audit_text = client.get("/api/v1/admin/audit", headers=admin_headers).text
    assert "9876543210" not in audit_text and "dev_otp" not in audit_text


def test_no_manual_identity_verification(client, user_headers, admin_headers):
    # Manual/admin verification was removed: access comes only from the automatic registry match.
    r = client.post("/api/v1/admin/advocates/verify", headers=admin_headers,
                    json={"advocate_code": "12345", "decision": "verified"})
    assert r.status_code in (404, 405)
    dash = client.get("/api/v1/admin/dashboard", headers=admin_headers).json()
    assert dash["users"]["google_linked_registry_verified"] == 2 and dash["users"]["legacy_unlinked"] == 0


def test_health(client):
    assert client.get("/health/live").json() == {"status": "ok"}
    assert client.get("/health/ready").json()["status"] == "ready"
    assert client.get("/openapi.json").status_code == 200


def test_cause_list_monitoring_buckets_and_configured_courts():
    from types import SimpleNamespace as R

    rows = [R(court_no="1", status="UPLOADED"), R(court_no="2", status="IN PROCESS"), R(court_no="5", status="ON LEAVE"),
            R(court_no="7", status="OD"), R(court_no="9", status=" uploaded ")]
    from app.services.live_board import cause_list_monitoring, configured_court_numbers

    assert configured_court_numbers("1-3, 7,x, 5-4") == ["1", "2", "3", "7"]
    m = cause_list_monitoring(rows)
    assert (m["observed"], m["uploaded"], m["pending"], m["not_sitting"]) == (5, 2, 1, 2)
    assert m["pending_courts"] == ["2"] and m["not_sitting_courts"] == ["5", "7"]
    assert m["not_observed_courts"][:4] == ["3", "4", "6", "8"] and m["not_observed"] == 30


def test_court_taken_off_the_upload_board_is_not_observed_or_pending(client, user_headers):
    """APHC lists some courts as IN PROCESS in the evening and removes them later."""
    from datetime import timedelta

    from app.db.base import utcnow
    from app.db.session import db_session
    from app.models import PublicationStatus
    from app.services.live_board import poll_publication_status

    with db_session() as db:
        list_date = poll_publication_status(db)["list_date"]
        db.add(PublicationStatus(list_date=list_date, court_no="14", status="IN PROCESS",
                                 fetched_at=utcnow() - timedelta(hours=12)))
    body = client.get("/api/v1/cause-list/status", headers=user_headers).json()
    assert "14" not in [c["court_no"] for c in body["courts"]] and "IN PROCESS" not in body["summary"]
    m = body["monitoring"]
    assert m["pending"] == 0 and m["pending_courts"] == [] and "14" in m["not_observed_courts"]
    assert m["observed"] == m["uploaded"] + m["pending"] + m["not_sitting"] == len(body["courts"])
    assert m["observed"] + m["not_observed"] == m["configured_courts"]
