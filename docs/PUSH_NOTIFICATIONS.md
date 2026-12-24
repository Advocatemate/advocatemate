# Push notifications

AdvocateMate sends real push notifications (FCM for Android, FCM → APNs for iOS). They reach the phone's
notification panel and lock screen whether the app is open, in the background or closed.

## How it works

1. **Events** – the backend polls the APHC display board (`live_board.poll_display_board`). Each poll runs:
   * `board_progress.record_board` + `notifications.cases_completed` – **Case Completed** (the board moved on
     twice without keeping the item back).
   * `custom_alerts.check_board` – custom alerts, same steps as below.
   * `matter_progress.check_board` – the user's own matters, saved cases and favourite advocates' matters:
     10, 5, 3 and 2 items ahead, then reached ("now being heard"). The board often jumps several items; the
     closest step is then sent with the real distance ("1 item ahead", "next to be called"), never skipped.
     When the board goes past an item without ever showing it, one **was passed** notice replaces the last step
     (confirmed on two readings, within 10 minutes of the jump; it says when the court has kept the item back).
     Every notice names the advocate (saved case or custom alert: the followed advocate on the item, else the
     counsel printed in the court's list); **court has started** for a followed matter;
     **Possible Matter Clash** when two followed matters in different courts are both within 5 items, repeated
     as the farther one comes to 4, 3, 2 and then 1 or none ahead (up to five notices per clash).
   * Cause List Monitoring (`cause_list_watch`): APHC's upload board is read every minute; a newly uploaded
     court list is read at once and "New matter found" is sent for the followed advocates in it. A full check of
     every followed advocate runs every 5 minutes from 16:00 and every 15 minutes before that.
   * Other jobs: cause list published, saved case listed, case details ready (names the advocate).
2. **Notification** – `notifications.notify` stores it (history in the app), de-duplicates per user and event
   (`dedupe_key`), checks the user's preference, then sends one FCM multicast to every active device of that
   user only. Invalid tokens are revoked; a temporary refusal by FCM is tried once more.
3. **Delivery** – live events and "New matter found" use the Android channel `advocatemate_live` (high importance: banner where the
   user allows it), everything else `advocatemate_updates`. A matter's updates share a tag (Android tag / iOS
   `apns-collapse-id`), so "2 items ahead" replaces "4 items ahead" instead of piling up.
4. **App** – `mobile/lib/features/notifications/push_service.dart` registers the device token, creates the
   channels, shows banners while the app is open (Android does not do this itself), and opens the right
   screen on tap (case details, Live Courts, advocate). On sign-out the device is unregistered and its token
   deleted, so a shared phone stops getting the previous user's notifications.

Users switch categories in **Settings → Notification preferences**: Live court, Favourite advocate, Case
progress, Case completion, Matter clash, Case upload (plus Case details ready and Announcements). Phone-level
notification permission is respected; the settings screen says when it is off.

## Credentials (never committed)

| What | Where it comes from | Where it goes |
|---|---|---|
| `google-services.json` (Android app `in.advocatemate.app`) | Firebase console → Project settings → Your apps | `C:\Users\Administrator\dev\scripts\advocatemate\` (read by `build_apks.ps1` → `FIREBASE_*` build settings) |
| **Service-account key** (JSON) for the backend | Firebase console → Project settings → Service accounts → *Generate new private key* | A secret file on the server; `FCM_ENABLED=true`, `FCM_CREDENTIALS_FILE=<path>`; `pip install -r requirements-push.txt` |
| `GoogleService-Info.plist` (iOS app) | Firebase console → add iOS app with the app's bundle id | `mobile/ios/Runner/` (git-ignored) |
| **APNs auth key** (`.p8`, Key ID, Team ID) | Apple Developer → Certificates, IDs & Profiles → Keys (Apple Push Notifications service) | Upload in Firebase console → Project settings → Cloud Messaging → Apple app configuration |
| Push Notifications capability | Apple Developer → Identifiers → the app id | Xcode → Runner → Signing & Capabilities (also sets `aps-environment`) |

Without the service-account key the backend records notifications (in-app history) but sends no pushes
(`delivery_status = skipped`, `push_not_configured`).

## Testing

* Backend: `tests/api/test_push_notifications.py` (recording FCM sender: steps sent once, right users and
  devices, tags, channels, preferences, invalid tokens, clash, court started) and
  `tests/api/test_board_completion.py`, `tests/api/test_custom_alerts_and_office.py`.
* App: `test/widget/notification_prefs_test.dart`.
* On a phone: build with Firebase on, sign in, allow notifications, run the backend with the key; check
  foreground, background, closed and locked states and tap navigation. A test build that must talk to a local
  test server (not the address in Remote Config) adds `--dart-define=REMOTE_API_ADDRESS=false`.
