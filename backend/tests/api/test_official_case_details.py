"""Additional case details from the court's case page (caseDetails1.jsp)."""

import pytest

from app.integrations.aphc.case_details import order_url, parse_case_details
from app.integrations.http import UpstreamIdentityMismatch, UpstreamNotFound, UpstreamParseError, UpstreamTimeout
from app.utils.case_identity import CaseIdentity
from tests.conftest import fixture_text

WP = CaseIdentity.parse("WP/11111/2026")
PAGE = "hcdbs/case_details.json"


def _case_id(client, headers, number="WP/11111/2026"):
    return client.get(f"/api/v1/case-details?case_number={number}", headers=headers).json()["identity"]["case_id"]


def test_parses_every_section():
    d = parse_case_details(fixture_text(PAGE), WP)
    assert (d["case_number"], d["source_case_number"], d["cino"]) == ("WP/11111/2026", "WPSR 22222/2026", "APHC010000012026")
    assert d["prayer"] == "pleased to issue a Writ of Mandamus (sample prayer)"
    assert d["information"]["filing_date"] == "2026-10-26" and "disposal_date" not in d["information"]
    assert d["ia_sr_filings"][0]["number"] == "IASR 333/2026"
    mp = d["miscellaneous_petitions"][0]
    assert mp["number"] == "IA 1/2026" and mp["order_text"] == "Pending"
    assert "order_date" not in mp and "legacy_case_number" not in mp  # "-" and "" are not provided
    assert d["usr_filings"][0]["remarks"] == "Main Case" and d["other_filings"][0]["number"] == "WPUSR 555/2026"
    assert d["connected_cases"] == [{"case_number": "WP 11112/2026"}]
    assert d["lower_court_records"][0]["decision_date"] == "2024-12-29" and "court_name" not in d["lower_court_records"][0]
    assert d["orders"][0]["document_url"] == "https://aphc.gov.in/hcorders/2026/206300111112026_1.pdf"
    assert d["vakalath"] == [{"side": "P", "party_no": "1", "advocate_name": "ADVOCATE ONE", "advocate_code": "12345"}]
    assert d["scrutiny"] == {"scrutiny_officer_name": "SMP"}  # the bare code "0" is not shown
    assert "address" not in d["respondents"][1]


def test_unknown_mismatched_and_malformed_answers():
    with pytest.raises(UpstreamNotFound):
        parse_case_details("\n[]\n", WP)
    with pytest.raises(UpstreamNotFound):
        parse_case_details('[{"error":"Invalid Request"}]', WP)
    with pytest.raises(UpstreamIdentityMismatch):
        parse_case_details(fixture_text(PAGE), CaseIdentity.parse("WP/11112/2026"))
    for bad in ("<html></html>", "{}", '["x"]'):
        with pytest.raises(UpstreamParseError):
            parse_case_details(bad, WP)


def test_order_links_only_from_validated_parts():
    assert order_url("APHC010000012026", "../../x") is None
    assert order_url("BAD", "206300111112026_1") is None and order_url(None, None) is None


def test_loaded_once_then_served_from_the_saved_copy(client, user_headers, fake_aphc):
    cid = _case_id(client, user_headers)
    before = client.get(f"/api/v1/cases/{cid}", headers=user_headers).json()
    assert before["unavailable_sections"] and before["unavailable_note"]
    r = client.post(f"/api/v1/cases/{cid}/official-details", headers=user_headers)
    assert r.status_code == 200, r.text
    assert r.json()["details"]["prayer"] and r.json()["stale"] is False
    client.post(f"/api/v1/cases/{cid}/official-details", headers=user_headers)
    assert [c for c in fake_aphc.calls if c[0] == "case_details"] == [("case_details", "WP/11111/2026")]
    # and it fills the gaps on the case page, without waiting for the case-status source
    after = client.get(f"/api/v1/cases/{cid}", headers=user_headers).json()
    assert after["identity"]["cino"] == "APHC010000012026" and after["information"]["status"] == "PENDING"
    assert [p["name"] for p in after["parties"]["respondents"]] == ["THE STATE OF ANDHRA PRADESH", "THE DISTRICT COLLECTOR"]
    assert after["advocates"]["vakalath"][0]["advocate_code"] == "12345"
    assert after["unavailable_sections"] == [] and after["unavailable_note"] is None


def test_failed_refresh_keeps_the_saved_copy(client, user_headers, fake_aphc, monkeypatch):
    from datetime import timedelta

    from app.services import official_details

    cid = _case_id(client, user_headers)
    fake_aphc.details_fail_with = UpstreamTimeout("slow")
    r = client.post(f"/api/v1/cases/{cid}/official-details", headers=user_headers)
    assert r.status_code >= 500 and r.json()["error"]["code"] == "upstream_timeout"
    fake_aphc.details_fail_with = None
    client.post(f"/api/v1/cases/{cid}/official-details", headers=user_headers)
    fake_aphc.details_fail_with = UpstreamTimeout("slow")
    monkeypatch.setattr(official_details, "MIN_FORCED_REFRESH", timedelta(0))
    r = client.post(f"/api/v1/cases/{cid}/official-details?refresh=true", headers=user_headers).json()
    assert r["stale"] is True and r["details"]["prayer"]


def test_unknown_case_is_a_404_not_an_empty_page(client, user_headers, fake_aphc):
    fake_aphc.details_fail_with = UpstreamNotFound("none")
    r = client.post(f"/api/v1/cases/{_case_id(client, user_headers)}/official-details", headers=user_headers)
    assert r.status_code == 404
