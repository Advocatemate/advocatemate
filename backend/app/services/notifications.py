"""Notification history + push delivery.

History is always written to PostgreSQL. Push delivery uses Firebase Cloud
Messaging only when FCM_ENABLED=true and a service-account file is configured;
otherwise notifications are recorded with delivery_status="skipped".
"""

from __future__ import annotations

import logging
import re
import uuid
from datetime import date

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.db.base import utcnow
from app.db.session import db_session
from app.models import (
    Advocate,
    AdvocateCaseLink,
    AdvocateProfile,
    Case,
    CauseList,
    CauseListItem,
    DeviceToken,
    FavouriteAdvocate,
    FavouriteCase,
    LexikaCaseStatusCache,
    LexikaCaseStatusEnrichmentJob,
    LexikaCaseVakalathMapping,
    Notification,
    NotificationPreference,
)
from app.services.progress_steps import names_text

logger = logging.getLogger(__name__)

CATEGORY_PREF = {
    "cause_list_publication": "cause_list_publication",
    "favourite_advocate": "favourite_advocates",
    "case_update": "case_updates",
    "court_board": "court_board",
    "enrichment": "enrichment",
    "announcement": "announcements",
    "case_completed": "case_completion",
    "custom_alert": "court_board",
    "case_progress": "case_updates",  # the user's own / saved matters moving up the board
    "favourite_progress": "favourite_advocates",  # a favourite advocate's matter moving up the board
    "matter_clash": "matter_clash",
}

# Android channels the app creates (mobile/lib/features/notifications/push_service.dart): live events use a
# high-importance channel (heads-up banners where the user allows them), the rest the default one.
LIVE_CHANNEL, UPDATES_CHANNEL = "advocatemate_live", "advocatemate_updates"
LIVE_CATEGORIES = {"custom_alert", "case_progress", "favourite_progress", "case_completed", "matter_clash"}


class PushSender:
    def __init__(self):
        self._app = None
        s = get_settings()
        self.enabled = bool(s.fcm_enabled and s.fcm_credentials_file)

    def _messaging(self):
        if self._app is None:
            import firebase_admin  # optional dependency (requirements-push.txt)
            from firebase_admin import credentials

            self._app = firebase_admin.initialize_app(credentials.Certificate(get_settings().fcm_credentials_file))
        from firebase_admin import messaging

        return messaging

    def send(self, tokens: list[str], title: str, body: str, data: dict[str, str], *, channel: str = UPDATES_CHANNEL,
             tag: str | None = None, thread: str | None = None) -> tuple[int, list[str]]:
        """Returns (success_count, invalid_tokens).

        ``tag`` replaces an earlier notification with the same tag in the device's notification panel (Android
        tag / iOS apns-collapse-id), so "4 items ahead" becomes "2 items ahead" instead of a second card.
        ``thread`` groups related notifications (iOS thread-id).
        """
        if not self.enabled or not tokens:
            return 0, []
        messaging = self._messaging()
        msg = messaging.MulticastMessage(
            tokens=tokens,
            notification=messaging.Notification(title=title, body=body),
            data=data,
            android=messaging.AndroidConfig(
                priority="high",
                collapse_key=tag,
                notification=messaging.AndroidNotification(channel_id=channel, tag=tag, default_sound=True,
                                                           visibility="public"),
            ),
            apns=messaging.APNSConfig(
                headers={"apns-priority": "10", "apns-push-type": "alert",
                         **({"apns-collapse-id": tag[:64]} if tag else {})},
                payload=messaging.APNSPayload(aps=messaging.Aps(sound="default", thread_id=thread)),
            ),
        )
        ok, invalid, retry = 0, [], []
        for attempt in (1, 2):  # a temporary refusal is tried once more: a live alert is no use later
            retry = []
            for token, r in zip(msg.tokens, messaging.send_each_for_multicast(msg).responses, strict=True):
                if r.success:
                    ok += 1
                elif type(r.exception).__name__ in ("UnregisteredError", "SenderIdMismatchError"):
                    invalid.append(token)
                else:
                    retry.append(token)
                    logger.warning("push refused (attempt %s): %s", attempt, type(r.exception).__name__)
            if not retry:
                break
            msg.tokens = retry
        return ok, invalid


_sender: PushSender | None = None


def sender() -> PushSender:
    global _sender
    if _sender is None:
        _sender = PushSender()
    return _sender


def _prefs(db: Session, user_id: uuid.UUID) -> NotificationPreference:
    p = db.get(NotificationPreference, user_id)
    if p is None:
        p = NotificationPreference(user_id=user_id)
        db.add(p)
        db.flush()
    return p


def notify(db: Session, user_id: uuid.UUID, *, category: str, title: str, body: str, dedupe_key: str,
           deep_link: str | None = None, data: dict | None = None, push_tag: str | None = None,
           urgent: bool = False) -> Notification | None:
    """Record (idempotently) and attempt delivery. Returns None if it was a duplicate.

    ``push_tag`` (optional) makes this notification replace an earlier one with the same tag on the device.
    ``urgent`` sends it on the live (pop-up) channel whatever its category.
    """
    n = Notification(user_id=user_id, category=category, title=title[:200], body=body, deep_link=deep_link,
                     data=data or {}, dedupe_key=dedupe_key[:160])
    try:
        with db.begin_nested():
            db.add(n)
            db.flush()
    except IntegrityError:
        return None
    pref_attr = CATEGORY_PREF.get(category)
    if pref_attr and not getattr(_prefs(db, user_id), pref_attr):
        n.delivery_status = "skipped"
        n.delivery_error = "preference_off"
        return n
    tokens = [t.token for t in db.scalars(
        select(DeviceToken).where(DeviceToken.user_id == user_id, DeviceToken.revoked_at.is_(None)))]
    if not sender().enabled:
        n.delivery_status, n.delivery_error = "skipped", "push_not_configured"
        return n
    if not tokens:
        n.delivery_status, n.delivery_error = "skipped", "no_device"
        return n
    try:
        payload = {"notification_id": str(n.id), "category": category, "deep_link": deep_link or ""}
        ok, invalid = sender().send(tokens, title, body, payload,
                                    channel=LIVE_CHANNEL if urgent or category in LIVE_CATEGORIES else UPDATES_CHANNEL,
                                    tag=push_tag, thread=category)
        for t in db.scalars(select(DeviceToken).where(DeviceToken.token.in_(invalid))):
            t.revoked_at = utcnow()
        n.delivery_status = "sent" if ok else "failed"
        n.delivery_error = None if ok else "no_successful_delivery"
    except Exception as e:  # noqa: BLE001
        logger.warning("push delivery failed: %s", type(e).__name__)
        n.delivery_status, n.delivery_error = "failed", type(e).__name__
    return n


# ----------------------------------------------------------------- triggers
def case_advocate_names(db: Session, user_id: uuid.UUID, case_id: uuid.UUID) -> str:
    """Whose case it is, for this user: their own or favourite advocates on it, else the advocates printed in
    the latest court list, else those in the saved case status; "" when none is known."""
    followed = select(AdvocateProfile.advocate_code).where(AdvocateProfile.user_id == user_id).union(
        select(FavouriteAdvocate.advocate_code).where(FavouriteAdvocate.user_id == user_id))
    on_case = select(AdvocateCaseLink.advocate_code).where(AdvocateCaseLink.case_id == case_id).union(
        select(LexikaCaseVakalathMapping.advocate_code).where(LexikaCaseVakalathMapping.case_id == case_id,
                                                              LexikaCaseVakalathMapping.advocate_code.is_not(None)))
    names = db.scalars(select(Advocate.name).where(
        Advocate.advocate_code.in_(followed), Advocate.advocate_code.in_(on_case)).order_by(Advocate.name)).all()
    if text := names_text(list(names)):
        return text
    listed = db.execute(
        select(CauseListItem.petitioner_advocates, CauseListItem.respondent_advocates)
        .join(CauseList, CauseList.id == CauseListItem.cause_list_id).where(CauseListItem.case_id == case_id)
        .order_by(CauseList.list_date.desc(), CauseListItem.sequence).limit(1)).first()
    if listed and (text := names_text([*(listed[0] or []), *(listed[1] or [])])):
        return text
    status = db.execute(select(LexikaCaseStatusCache.petitioner_advocate, LexikaCaseStatusCache.respondent_advocate)
                        .where(LexikaCaseStatusCache.case_id == case_id)).first()
    return names_text([n for n in status if n]) if status else ""


def enrichment_finished(case_id: uuid.UUID, job_id: uuid.UUID, succeeded: bool) -> None:
    with db_session() as db:
        job = db.get(LexikaCaseStatusEnrichmentJob, job_id)
        case = db.get(Case, case_id)
        if not job or not case or not job.requested_by_user_id:
            return
        title = "Case details updated" if succeeded else "Case details could not be updated"
        names = case_advocate_names(db, job.requested_by_user_id, case_id)
        who = f"Advocate {names}: " if names else ""
        body = (f"{who}Latest details for {case.canonical_key} are now available."
                if succeeded else f"{who}We could not retrieve details for {case.canonical_key}. Showing saved information.")
        notify(db, job.requested_by_user_id, category="enrichment", title=title, body=body,
               dedupe_key=f"enrich:{job_id}:{job.status}", deep_link=f"advocatemate://cases/{case_id}",
               data={"case_id": str(case_id)})


def publication_changes(db: Session, list_date: date, changes: list[tuple[str, str | None, str]]) -> int:
    """Tell users when any court's list for the date becomes UPLOADED (one message per date)."""
    if not any(new == "UPLOADED" and old != "UPLOADED" for _, old, new in changes):
        return 0
    count = 0
    for (user_id,) in db.execute(select(AdvocateProfile.user_id)):
        if notify(db, user_id, category="cause_list_publication",
                  title="Cause list published",
                  body=f"Cause lists for {list_date.strftime('%d-%m-%Y')} are being published by APHC.",
                  dedupe_key=f"publication:{list_date.isoformat()}",
                  deep_link=f"advocatemate://cause-list/daily?date={list_date.isoformat()}"):
            count += 1
    return count


def name_key(name: str | None) -> str:
    return " ".join(re.sub(r"[^A-Z0-9]+", " ", (name or "").upper()).split())


def advocate_side(name: str | None, matter: dict) -> str | None:
    """"Petitioner" / "Respondent" when the advocate's name appears on exactly one side of the matter in the
    court's printed list; None when the list is not synced or the name is on both or neither side."""
    key = name_key(name)
    if not key:
        return None

    def on(names) -> bool:
        return any(key == (n := name_key(x)) or (len(key) > 5 and key in n) for x in names or [])

    pet, res = on(matter.get("petitioner_advocates")), on(matter.get("respondent_advocates"))
    if pet != res:
        return "Petitioner" if pet else "Respondent"
    return None


def new_matters_found(db: Session, advocate_code: str, list_date: date, listing: dict) -> int:
    """"New matter found for <advocate>": one notice per listed matter, to users who follow the advocate
    (favourite) or whose own code it is. The body reads "Court 29 • Item 91 • CC/1234/2014 • Petitioner •
    2026-12-14 • INTERLOCUTORY"; side and stage are left out when the court's list is not synced yet.

    A matter is notified once per user, even when several of the user's advocates appear on it."""
    fav = set(db.scalars(select(FavouriteAdvocate.user_id).where(FavouriteAdvocate.advocate_code == advocate_code)))
    own = set(db.scalars(select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == advocate_code)))
    if not (fav or own):
        return 0
    name = listing.get("advocate_name") or advocate_code
    count = 0
    for group in listing.get("courts", []):
        court = group["court_no"]
        for m in group.get("cases", []):
            number = m.get("case_number") or m.get("raw_case")
            if not number:
                continue
            body = " • ".join(p for p in (f"Court {court}", f"Item {m.get('item_no')}", number,
                                          advocate_side(name, m), list_date.isoformat(), m.get("stage")) if p)
            prefix = _list_prefix(m.get("list_type"))
            key = f"newmatter:{list_date.isoformat()}:{prefix}-{court}-{m.get('item_no')}:{number}"
            link = (f"advocatemate://cases/{m['case_id']}" if m.get("case_id")
                    else f"advocatemate://cause-list/advocate/{advocate_code}?date={list_date.isoformat()}")
            for user_id in sorted(own | fav, key=str):
                if notify(db, user_id, category="case_update" if user_id in own else "favourite_advocate",
                          title=f"New matter found for {name}", body=body, dedupe_key=key, deep_link=link, urgent=True,
                          data={"advocate_code": advocate_code, "court_no": court, "item_no": m.get("item_no"),
                                "case_number": number, "list_date": list_date.isoformat()}):
                    count += 1
    return count


def favourite_case_listed(db: Session, case_id: uuid.UUID, list_date: date, court_no: str, item_no: str) -> int:
    count = 0
    case = db.get(Case, case_id)
    for fav in db.scalars(select(FavouriteCase).where(FavouriteCase.case_id == case_id)):
        if notify(db, fav.user_id, category="case_update", title="Saved case listed",
                  body=f"{case.canonical_key} is listed in Court {court_no}, item {item_no} on "
                       f"{list_date.strftime('%d-%m-%Y')}.",
                  dedupe_key=f"favcase:{case_id}:{list_date.isoformat()}:{court_no}:{item_no}",
                  deep_link=f"advocatemate://cases/{case_id}"):
            count += 1
    return count


def matter_tag(list_date: date, court_no: str, prefix: str, item_no: str) -> str:
    """Device-side tag for one matter's live updates, so each new update replaces the last one."""
    return f"m:{list_date.isoformat()}:{court_no}:{prefix}-{item_no}"


def _list_prefix(list_type: str | None) -> str:
    """Lexika "Daily" / "Supplementary" -> the display board's item prefix (D / S)."""
    return (list_type or "").strip()[:1].upper()


def cases_completed(db: Session, items) -> int:
    """"Case Completed" for each case on items the display board confirmed as completed.

    Recipients: users whose own advocate code or favourite advocates were listed on the item (from the
    source's advocate-wise list), and users who saved a case listed on it. One notification per user,
    case and item, however many of their advocates appear on it.
    """
    count = 0
    for it in items:
        # case_id -> {"case_number", "advocates": {code: name}, "users": set()}
        cases: dict[uuid.UUID, dict] = {}
        links = db.scalars(select(AdvocateCaseLink).where(
            AdvocateCaseLink.list_date == it.list_date, AdvocateCaseLink.court_no == it.court_no,
            AdvocateCaseLink.item_no == it.item_no))
        for link in links:
            if _list_prefix(link.list_type) != it.list_prefix:
                continue
            entry = cases.setdefault(link.case_id, {"advocates": {}, "users": set()})
            adv = db.get(Advocate, link.advocate_code)
            entry["advocates"][link.advocate_code] = adv.name if adv else None
            entry["users"].update(db.scalars(
                select(FavouriteAdvocate.user_id).where(FavouriteAdvocate.advocate_code == link.advocate_code)))
            entry["users"].update(db.scalars(
                select(AdvocateProfile.user_id).where(AdvocateProfile.advocate_code == link.advocate_code)))
        listed = db.scalars(
            select(CauseListItem.case_id).join(CauseList, CauseList.id == CauseListItem.cause_list_id).where(
                CauseList.list_type == it.list_prefix, CauseList.list_date == it.list_date,
                CauseList.court_no == it.court_no, CauseListItem.item_no == it.item_no,
                CauseListItem.case_id.is_not(None)))
        for case_id in set(listed):
            saved_by = set(db.scalars(select(FavouriteCase.user_id).where(FavouriteCase.case_id == case_id)))
            if saved_by:
                cases.setdefault(case_id, {"advocates": {}, "users": set()})["users"].update(saved_by)

        for case_id, entry in cases.items():
            case = db.get(Case, case_id)
            if case is None or not entry["users"]:
                continue
            names = [n or code for code, n in sorted(entry["advocates"].items())]
            who = f" ({', '.join(names)})" if names else ""
            body = f"{case.canonical_key}{who} \u2014 Court {it.court_no}, Item {it.item_no} has been completed."
            for user_id in entry["users"]:
                if notify(db, user_id, category="case_completed", title="Case Completed", body=body,
                          dedupe_key=f"completed:{it.list_date.isoformat()}:{it.court_no}:{it.list_prefix}-"
                                     f"{it.item_no}:{case_id}",
                          deep_link=f"advocatemate://cases/{case_id}",
                          push_tag=matter_tag(it.list_date, it.court_no, it.list_prefix, it.item_no),
                          data={"status": "completed", "case_id": str(case_id), "case_number": case.canonical_key,
                                "court_no": it.court_no, "item_no": it.item_no, "list_prefix": it.list_prefix,
                                "list_date": it.list_date.isoformat(),
                                "advocates": [{"code": c, "name": n} for c, n in sorted(entry["advocates"].items())]}):
                    count += 1
    return count
