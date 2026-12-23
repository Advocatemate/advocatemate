"""Assemble the case-details response from what the sources actually returned.

Fields are omitted (not nulled-in with guesses) when no source provided them.
"""

from __future__ import annotations

import uuid

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.db.base import as_utc
from app.models import (
    AdvocateCaseLink,
    Case,
    CauseList,
    CauseListItem,
    LexikaCaseParty,
    LexikaCaseVakalathMapping,
)
from app.services import enrichment, official_details


def _drop_empty(d: dict) -> dict:
    return {k: v for k, v in d.items() if v not in (None, "", [], {})}


def _fill_from_official(o: dict, identity: dict, information: dict, parties: dict, advocates: dict) -> None:
    """Add what the court's own case page says wherever the case-status source left a gap; never replaces it."""
    for k, v in _drop_empty({"main_number": o.get("case_number"), "sr_number": o.get("source_case_number"),
                             "cino": o.get("cino")}).items():
        identity.setdefault(k, v)
    for k, v in (o.get("information") or {}).items():
        information.setdefault(k, v)
    if parties.get("summary_source") == "cause_list" and (o.get("petitioner") or o.get("respondent")):
        for k in ("petitioner_summary", "respondent_summary", "summary_source"):
            parties.pop(k, None)
    for k in ("petitioner", "respondent"):
        if o.get(k):
            parties.setdefault(f"{k}_summary", o[k])
        if o.get(f"{k}_advocate"):
            advocates.setdefault(f"{k}_advocate", o[f"{k}_advocate"])
    for k in ("petitioners", "respondents"):
        if o.get(k) and not parties.get(k):
            parties[k] = [_drop_empty({"party_no": p.get("party_no"), "name": p.get("name"),
                                       "description": p.get("address")}) for p in o[k]]
    if o.get("vakalath") and not advocates.get("vakalath"):
        advocates["vakalath"] = o["vakalath"]


def build(db: Session, case: Case, *, user_id: uuid.UUID | None = None, request_enrichment: bool = True) -> dict:
    if request_enrichment:
        enrichment.request_enrichment(db, case, user_id=user_id)
    row = enrichment.cache_row(db, case.id)

    identity = {
        "case_id": str(case.id),
        "case_type": case.case_type,
        "case_number": case.case_number,
        "case_year": case.case_year,
        "display": case.canonical_key,
    }
    information: dict = {}
    parties: dict = {}
    advocates: dict = {}
    additional: dict = {}
    if row is not None:
        identity.update(_drop_empty({"main_number": row.main_number, "sr_number": row.sr_number}))
        information = _drop_empty(
            {
                "status": row.status,
                "filing_date": row.filing_date,
                "registration_date": row.registration_date,
                "listing_date": row.listing_date,
                "disposal_date": row.disposal_date,
                "disposal_type": row.disposal_type,
                "purpose": row.purpose,
                "bench": row.judges,
                "case_category": row.case_category,
                "category": row.category,
                "sub_category": row.sub_category,
                "district": row.district,
            }
        )
        parties = _drop_empty(
            {
                "petitioner_summary": row.petitioner,
                "respondent_summary": row.respondent,
                "petitioners": [
                    _drop_empty({"party_no": p.party_no, "name": p.name, "description": p.description})
                    for p in db.scalars(
                        select(LexikaCaseParty)
                        .where(LexikaCaseParty.case_id == case.id, LexikaCaseParty.side == "P")
                        .order_by(LexikaCaseParty.party_no)
                    )
                ],
                "respondents": [
                    _drop_empty({"party_no": p.party_no, "name": p.name, "description": p.description})
                    for p in db.scalars(
                        select(LexikaCaseParty)
                        .where(LexikaCaseParty.case_id == case.id, LexikaCaseParty.side == "R")
                        .order_by(LexikaCaseParty.party_no)
                    )
                ],
            }
        )
        advocates = _drop_empty(
            {
                "petitioner_advocate": row.petitioner_advocate,
                "respondent_advocate": row.respondent_advocate,
                "vakalath": [
                    _drop_empty(
                        {
                            "side": v.side,
                            "party_no": v.party_no,
                            "advocate_name": v.advocate_name,
                            "advocate_code": v.advocate_code,
                        }
                    )
                    for v in db.scalars(
                        select(LexikaCaseVakalathMapping)
                        .where(LexikaCaseVakalathMapping.case_id == case.id)
                        .order_by(LexikaCaseVakalathMapping.side, LexikaCaseVakalathMapping.party_no)
                    )
                ],
            }
        )
        if row.extra_fields:
            additional["other_source_fields"] = row.extra_fields

    # Listing history we have observed in synced cause lists (newest first).
    listings = []
    for item, cl in db.execute(
        select(CauseListItem, CauseList)
        .join(CauseList, CauseList.id == CauseListItem.cause_list_id)
        .where(CauseListItem.case_id == case.id)
        .order_by(CauseList.list_date.desc())
        .limit(30)
    ):
        listings.append(
            _drop_empty(
                {
                    "list_date": cl.list_date,
                    "list_type": cl.list_type,
                    "court_no": cl.court_no,
                    "item_no": item.item_no,
                    "bench": cl.bench,
                    "stage": item.stage,
                    "applications": item.applications,
                }
            )
        )
        if "petitioner_summary" not in parties and item.petitioner:
            parties["petitioner_summary"] = item.petitioner
            parties["respondent_summary"] = item.respondent
            parties["summary_source"] = "cause_list"
    if listings:
        additional["observed_listings"] = listings
        apps = listings[0].get("applications")
        if apps:
            additional["applications_in_latest_listing"] = apps

    links = db.scalars(
        select(AdvocateCaseLink).where(AdvocateCaseLink.case_id == case.id).order_by(AdvocateCaseLink.list_date.desc())
    ).all()
    if links:
        advocates["listed_for_advocate_codes"] = sorted({link.advocate_code for link in links})

    official = official_details.saved(db, case.id)
    if official is not None:
        _fill_from_official(official.details, identity, information, parties, advocates)
    # Until they have been loaded (POST /cases/{id}/official-details; app versions before 1.0.10 do not ask).
    unavailable = [] if official is not None else [
        "orders",
        "connected_matters",
        "lower_court_details",
        "ia_details",
        "usr_details",
        "mp_details",
    ]
    return {
        "identity": identity,
        "information": information,
        "parties": parties,
        "advocates": advocates,
        "additional": additional,
        "enrichment": enrichment.status_payload(db, case),
        "provenance": {
            "source": row.source if row else None,
            "fetched_at": as_utc(row.fetched_at) if row else None,
            "client_version": row.client_version if row else None,
            "parser_version": row.parser_version if row else None,
            "sections": row.sections if row else {},
        },
        "unavailable_sections": unavailable,
        "unavailable_note": None if official is not None else (
            "Orders, filings, connected cases and lower-court details are not available here yet. "
            "They load when the case is opened in the latest version of the app."
        ),
    }
