"""Complete case details from the official cause-list site: ``POST /Hcdbs/caseDetails1.jsp?casedet=WP/1/2026``.

The same request the "case" links on APHC's cause-list page make. It answers a JSON list with one object, ``[]``
when the case is unknown, or ``[{"error": "..."}]``. Values are kept as the court prints them; "-", "" and the
site's filler dates mean "not provided" and are left out. Nothing is inferred.
"""

from __future__ import annotations

import json
import re

from app.integrations.http import (
    UpstreamIdentityMismatch,
    UpstreamNotFound,
    UpstreamParseError,
)
from app.utils.case_identity import CaseIdentity, InvalidCaseIdentity, same_case

PARSER_VERSION = "1.0"
_FILLER_DATES = {"01/01/1900", "01/01/5000", "01-01-1900", "01-01-5000", "1900-01-01"}
_ISO = re.compile(r"^(\d{4})-(\d{2})-(\d{2})$")
_DMY = re.compile(r"^(\d{1,2})[-/](\d{1,2})[-/](\d{4})$")
_PARTY_REF = re.compile(r"^\s*(\d{1,4})\s*\(\s*([PR])\s*\)\s*$", re.IGNORECASE)
_ORDER_NO = re.compile(r"^[A-Za-z0-9_-]{3,60}$")
_CINO = re.compile(r"^[A-Z]{4}\d{12}$")


def _text(v) -> str | None:
    s = " ".join(str(v).split()) if v is not None else ""
    return None if s in ("", "-", "--", "NA", "N/A", "null") else s


def _date(v) -> str | None:
    """ISO date; the text itself when it is not a date the site normally prints."""
    s = _text(v)
    if s is None or s in _FILLER_DATES:
        return None
    if _ISO.match(s):
        return s
    m = _DMY.match(s)
    return f"{m.group(3)}-{int(m.group(2)):02d}-{int(m.group(1)):02d}" if m else s


def _clean(d: dict) -> dict:
    return {k: v for k, v in d.items() if v is not None}


def _rows(obj: dict, key: str) -> list[dict]:
    v = obj.get(key)
    return [r for r in v if isinstance(r, dict)] if isinstance(v, list) else []


def _records(obj: dict, key: str, build) -> list[dict]:
    return [r for r in (_clean(build(x)) for x in _rows(obj, key)) if r]


def order_url(cino: str | None, order_no: str | None) -> str | None:
    """The order's PDF, built as APHC's own page builds it: /hcorders/<year in the CINO>/<order no>.pdf."""
    if not cino or not order_no or not _CINO.match(cino) or not _ORDER_NO.match(order_no):
        return None
    return f"https://aphc.gov.in/hcorders/{cino[12:16]}/{order_no}.pdf"


def _parties(obj: dict, key: str, no: str, name: str) -> list[dict]:
    return _records(obj, key, lambda r: {"party_no": _text(r.get(no)), "name": _text(r.get(name)),
                                         "address": _text(r.get("address"))})


def _vakalath(obj: dict) -> list[dict]:
    out = []
    for r in _rows(obj, "vakalathdetails"):
        name, m = _text(r.get("advname")), _PARTY_REF.match(str(r.get("vaktype") or ""))
        if name and m:  # an advocate without a party reference is not mapped to anyone
            out.append(_clean({"side": m.group(2).upper(), "party_no": m.group(1), "advocate_name": name,
                               "advocate_code": _text(r.get("advcd"))}))
    return out


def _filing(r: dict) -> dict:
    return {"number": _text(r.get("usrnum")), "filing_date": _date(r.get("usrdate")),
            "advocate_name": _text(r.get("usradv")), "type": _text(r.get("usrtype")),
            "remarks": _text(r.get("usrremarks"))}


def parse_case_details(text: str, identity: CaseIdentity) -> dict:
    try:
        data = json.loads(text.strip(), strict=False)
    except ValueError as e:
        raise UpstreamParseError("case details are not JSON") from e
    if data == []:
        raise UpstreamNotFound("the court has no details for this case")
    if not isinstance(data, list) or not isinstance(data[0], dict):
        raise UpstreamParseError("unexpected case-details shape")
    o = data[0]
    if _text(o.get("error")):
        raise UpstreamNotFound(f"the court returned: {_text(o.get('error'))}"[:200])
    try:
        returned = CaseIdentity.parse(_text(o.get("maincasenum")) or "")
    except InvalidCaseIdentity as e:
        raise UpstreamParseError("case details without a case number") from e
    if not same_case(returned, identity):
        raise UpstreamIdentityMismatch("the court returned another case")

    cino = _text(o.get("cino"))
    short_order = _text(o.get("shortordername"))
    return {
        "case_number": returned.slash,
        "source_case_number": _text(o.get("srcasenum")),
        "cino": cino,
        "information": _clean({
            "status": _text(o.get("pdrstatus")),
            "purpose": _text(o.get("purname")),
            "nature": _text(o.get("naturecd")),
            "filing_date": _date(o.get("filingdate")),
            "registration_date": _date(o.get("registrationdate")),
            "listing_date": _date(o.get("nexthdate")),
            "disposal_date": _date(o.get("dispdate")),
            "disposal_type": _text(o.get("disptype")),
            "category": _text(o.get("subject")),
            "sub_category": _text(o.get("subject1")),
            "sub_sub_category": _text(o.get("subject2")),
            "district": _text(o.get("district")),
        }),
        "petitioner": _text(o.get("petitioner")),
        "respondent": _text(o.get("respondent")),
        "petitioner_advocate": _text(o.get("petitioneradv")),
        "respondent_advocate": _text(o.get("respondentadv")),
        "petitioners": _parties(o, "petdetails", "psno", "pname"),
        "respondents": _parties(o, "resdetails", "rsno", "rname"),
        "vakalath": _vakalath(o),
        # the sections of "Additional Case Details", in the order shown
        "prayer": _text(o.get("prayer")),
        "ia_sr_filings": _records(o, "iasrdetails", lambda r: {
            "number": _text(r.get("iasrnum")), "filing_date": _date(r.get("iasrdate")),
            "advocate_name": _text(r.get("iasradv")), "type": _text(r.get("iasrtype")),
            "status": _text(r.get("iasrstatus"))}),
        "miscellaneous_petitions": _records(o, "mpdetails", lambda r: {
            "number": _text(r.get("mpcasenum")), "legacy_case_number": _text(r.get("oldmpcasenum")),
            "filing_date": _date(r.get("dateofiafiling")), "advocate_name": _text(r.get("advname")),
            "paper_type": _text(r.get("papertype")), "relief_or_offence": _text(r.get("reliefoffense")),
            "order_text": _text(r.get("order")), "order_date": _date(r.get("orderdate"))}),
        "usr_filings": _records(o, "usrdetails", _filing),
        "other_filings": _records(o, "vakalathdetails1", _filing),
        "connected_cases": _records(o, "condetails", lambda r: {"case_number": _text(r.get("concasenum"))}),
        "lower_court_records": _records(o, "lcdetails", lambda r: {
            "court_name": _text(r.get("lccourt")), "district": _text(r.get("lcdist")),
            "ea_number": _text(r.get("eanum")), "judge_name": _text(r.get("lcjudge")),
            "decision_date": _date(r.get("lcjudgedate"))}),
        "orders": _records(o, "orderdetails", lambda r: {
            "case_number": _text(r.get("caseno")), "order_date": _date(r.get("orderdt")),
            "judge_name": _text(r.get("judgename")), "document_name": _text(r.get("docuname")),
            "order_number": _text(r.get("orderno")), "document_url": order_url(cino, _text(r.get("orderno")))}),
        "scrutiny": _clean({
            "conversion_status": _text(o.get("convstatus")),
            "scrutiny_officer_name": _text(o.get("scrutinyofcname")),
            # a bare number is the site's internal code, not a description
            "short_order_name": None if short_order and short_order.isdigit() else short_order,
        }),
        "historical_judges": [n for n in [_text(o.get("judname"))] if n],
    }
