import 'dart:io';
import 'dart:ui' show Color;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../routing/app_router.dart';
import '../../shared/personal_repository.dart';
import '../dashboard/dashboard_screen.dart';
import 'notifications_screen.dart';

/// Overridden in main() with the result of Firebase initialisation.
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// Android channels. Ids match the backend (app/services/notifications.py LIVE_CHANNEL / UPDATES_CHANNEL).
/// Live court updates are high importance so Android shows them as banners (when the user allows it).
const liveChannel = AndroidNotificationChannel(
  'advocatemate_live',
  'Live court updates',
  description: 'Items ahead, your case reached or completed, custom alerts and possible matter clashes.',
  importance: Importance.high,
);
const updatesChannel = AndroidNotificationChannel(
  'advocatemate_updates',
  'Cause lists and updates',
  description: 'Cause lists published, cases listed and case details ready.',
);

const _statusBarIcon = 'ic_stat_advocatemate';
const _brandGold = Color(0xFFB8964E);

/// Notification id for a push shown while the app is open. Android replaces a notification only when both id
/// and tag match; when the app is in the background or closed, Firebase posts tagged pushes with id 0, so a
/// tagged push (one matter's live updates) uses id 0 too and always replaces that matter's earlier card,
/// whichever way it was shown. Untagged pushes get their own id.
int notificationIdFor(String? tag, String? fallback) =>
    tag != null && tag.isNotEmpty ? 0 : ((fallback ?? '').hashCode & 0x7ffffffe) + 1;

/// Whether the phone lets AdvocateMate show notifications (null when push is not set up in this build).
final pushPermissionProvider = FutureProvider.autoDispose<AuthorizationStatus?>((ref) async {
  if (!ref.watch(firebaseReadyProvider)) return null;
  return (await FirebaseMessaging.instance.getNotificationSettings()).authorizationStatus;
});

/// Push notifications: device registration, display while the app is open, and tap navigation.
///
/// Delivery while the app is in the background, closed or the phone is locked is done by the system from
/// the FCM / APNs notification payload; this service handles the rest. A no-op when Firebase is not set up.
class PushService {
  PushService(this._ref);
  final Ref _ref;
  final _local = FlutterLocalNotificationsPlugin();
  bool _started = false;
  GoRouter? _router;
  String? _deviceId;

  Future<void> onSignedIn(GoRouter router) async {
    if (!_ref.read(firebaseReadyProvider) || _started) return;
    _started = true;
    _router = router;
    try {
      await _setUpLocalNotifications();
      final fm = FirebaseMessaging.instance;
      // Android 13+ (POST_NOTIFICATIONS) and iOS ask the user here; a refusal is respected.
      final settings = await fm.requestPermission(alert: true, badge: true, sound: true);
      _ref.invalidate(pushPermissionProvider);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // iOS shows banners itself while the app is open when told to; Android needs _showWhileOpen.
      await fm.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);

      final token = await fm.getToken();
      if (token != null) await _register(token);
      fm.onTokenRefresh.listen(_register);

      FirebaseMessaging.onMessage.listen(_showWhileOpen);
      final initial = await fm.getInitialMessage(); // tapped while the app was closed
      if (initial != null) _open(initial.data['deep_link'] as String?);
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data['deep_link'] as String?)); // in background
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _open(launch!.notificationResponse?.payload);
    } catch (e) {
      debugPrint('Push setup skipped: $e');
    }
  }

  /// Before sign-out: this phone stops receiving the signed-out user's notifications.
  Future<void> onSigningOut() async {
    if (!_ref.read(firebaseReadyProvider)) return;
    try {
      if (_deviceId != null) await _ref.read(personalRepositoryProvider).unregisterDevice(_deviceId!);
      await FirebaseMessaging.instance.deleteToken();
      await _local.cancelAll();
    } catch (e) {
      debugPrint('Push sign-out cleanup incomplete: $e');
    } finally {
      _deviceId = null;
      _started = false;
    }
  }

  Future<void> _setUpLocalNotifications() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_statusBarIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _open(r.payload),
    );
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(liveChannel);
    await android?.createNotificationChannel(updatesChannel);
  }

  /// Android does not display FCM notifications while the app is in the foreground, so show them here
  /// (same channel, tag and text as the system would). iOS already shows them (presentation options).
  Future<void> _showWhileOpen(RemoteMessage m) async {
    _ref.invalidate(notificationsProvider);
    _ref.invalidate(unreadCountProvider);
    final n = m.notification;
    if (n == null || !Platform.isAndroid) return;
    final channel = n.android?.channelId == liveChannel.id ? liveChannel : updatesChannel;
    final tag = n.android?.tag;
    await _local.show(
      id: notificationIdFor(tag, m.messageId),
      title: n.title,
      body: n.body,
      payload: m.data['deep_link'] as String?,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: channel.importance,
          priority: channel.importance == Importance.high ? Priority.high : Priority.defaultPriority,
          tag: tag,
          icon: _statusBarIcon,
          color: _brandGold,
          visibility: NotificationVisibility.public,
          styleInformation: BigTextStyleInformation(n.body ?? ''),
        ),
      ),
    );
  }

  void _open(String? deepLink) {
    final loc = deepLinkToLocation(deepLink);
    if (loc != null && _router != null) openInApp(_router!, loc);
  }

  Future<void> _register(String token) async {
    _deviceId = await _ref
        .read(personalRepositoryProvider)
        .registerDevice(token: token, platform: Platform.isIOS ? 'ios' : 'android', locale: Platform.localeName.split('_').first);
  }
}

final pushServiceProvider = Provider<PushService>(PushService.new);
