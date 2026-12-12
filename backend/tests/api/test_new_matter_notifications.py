"""Court sitting details on an advocate's list, and "New matter found" notices (one per matter and user)."""

from datetime import date

from sqlalchemy import select

from app.db.session import db_session
from app.models import Advocate, AdvocateProfile, FavouriteAdvocate, Notification
from app.services import advocates, notifications

DAY = date(2026, 11, 18)


def _sync_court_3(client, headers):
    assert client.get("/api/v1/cause-list/court/3?list_type=D&date=2026-11-18", headers=headers).status_code == 200


def test_advocate_list_carries_the_courts_sitting_notes(client, user_headers):
    _sync_court_3(client, user_headers)
    body = client.get("/api/v1/cause-list/advocate/12345?date=2026-11-18", headers=user_headers).json()
    courts = {c["court_no"]: c for c in body["courts"]}
    c3 = courts["3"]
    assert c3["sitting_time"] == "10:30 AM" and c3["proceeding_mode"] == "Hybrid Mode"
    assert c3["sitting_notes"][0].startswith("To be Heard on Wednesday The 18th day of November 2026(AT 10:30 AM")
    assert all(not n.startswith("(") for n in c3["sitting_notes"])  # list titles are not sitting notes
    # a court whose list is not synced has no notes rather than invented ones
    assert courts["1"]["sitting_notes"] == [] and courts["1"]["sitting_time"] is None
    assert courts["1"]["proceeding_mode"] is None


def test_advocate_side_from_the_printed_list():
    matter = {"petitioner_advocates": ["P SAMPLE KUMAR", "ADVOCATE TWO S"], "respondent_advocates": ["GP"]}
    assert notifications.advocate_side("ADVOCATE TWO S", matter) == "Petitioner"
    assert notifications.advocate_side("GP", {"petitioner_advocates": [], "respondent_advocates": ["GP"]}) == "Respondent"
    assert notifications.advocate_side("SOMEONE ELSE", matter) is None
    assert notifications.advocate_side("GP", {"petitioner_advocates": ["GP"], "respondent_advocates": ["GP"]}) is None


def test_new_matter_found_once_per_matter_and_user(client, user_headers):
    _sync_court_3(client, user_headers)
    with db_session() as db:
        user_id = db.scalar(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == "12345"))
        listing = advocates.advocate_cause_list(db, "12345", DAY)
        matters = sum(len(c["cases"]) for c in listing["courts"])
        name = listing["advocate_name"]
        assert notifications.new_matters_found(db, "12345", DAY, listing) == matters
        assert notifications.new_matters_found(db, "12345", DAY, listing) == 0  # no repeats
        # a favourite advocate on the same matters adds nothing: each matter is notified once per user
        db.add(Advocate(advocate_code="55555", name="FAVOURITE FIVE", source="test"))
        db.flush()
        db.add(FavouriteAdvocate(user_id=user_id, advocate_code="55555"))
        db.flush()
        same = dict(listing, advocate_code="55555", advocate_name="FAVOURITE FIVE")
        assert notifications.new_matters_found(db, "55555", DAY, same) == 0
        rows = db.scalars(select(Notification).where(Notification.user_id == user_id,
                                                     Notification.dedupe_key.like("newmatter:%"))).all()
    assert len(rows) == matters
    assert {r.title for r in rows} == {f"New matter found for {name}"}
    by_court = {r.data["court_no"]: r for r in rows}
    synced = by_court["3"].body.split(" • ")
    assert synced[:3] == ["Court 3", "Item 1", "WP/11111/2026"]
    assert synced[-2:] == ["2026-11-18", "ADMISSION (OTHER SUBJECTS)"]
    # court 1's list is not synced: no side or stage, never a guess
    assert by_court["1"].body == "Court 1 • Item 28.1 • WP(PIL)/22/2025 • 2026-11-18"
    assert by_court["3"].category == "case_update"  # the user's own code


def test_favourite_advocates_matters_reach_their_followers(client, user_headers):
    _sync_court_3(client, user_headers)
    with db_session() as db:
        user_id = db.scalar(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == "12345"))
        db.add(Advocate(advocate_code="55555", name="FAVOURITE FIVE", source="test"))
        db.flush()
        db.add(FavouriteAdvocate(user_id=user_id, advocate_code="55555"))
        db.flush()
        listing = dict(advocates.advocate_cause_list(db, "12345", DAY), advocate_code="55555",
                       advocate_name="FAVOURITE FIVE")
        assert notifications.new_matters_found(db, "55555", DAY, listing) > 0
        row = db.scalars(select(Notification).where(Notification.user_id == user_id)).first()
    assert row.title == "New matter found for FAVOURITE FIVE" and row.category == "favourite_advocate"
