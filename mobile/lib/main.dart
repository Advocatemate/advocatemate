import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'config/api_endpoint.dart';
import 'config/env.dart';
import 'core/providers.dart';
import 'features/notifications/push_service.dart';
import 'storage/preferences.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Keep Android's launch screen (which shows the same logo) until the logo image is decoded, so the
  // splash's first frame already has it and there is no blank or flicker between the two.
  binding.deferFirstFrame();
  final logoReady = _precacheLogo();
  _registerFontLicences();
  final firebaseReady = await _initFirebase();
  // Backend address: Remote Config (changeable without a new APK) when Firebase is set up, else the built-in one.
  final endpointSource = firebaseReady && Env.remoteApiAddress ? RemoteConfigEndpointSource() : null;
  final (prefs, apiBaseUrl) = await (AppPreferences.load(), resolveApiBaseUrl(endpointSource)).wait;

  runApp(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        firebaseReadyProvider.overrideWithValue(firebaseReady),
        apiBaseUrlProvider.overrideWith(() => ApiBaseUrl(initial: apiBaseUrl, source: endpointSource)),
      ],
      child: const AdvocateMateApp(),
    ),
  );
  await logoReady;
  binding.allowFirstFrame();
}

/// Decodes the splash logo into the image cache (gives up after 2 s rather than hold the app).
Future<void> _precacheLogo() {
  final done = Completer<void>();
  final stream = const AssetImage('assets/images/logo.png').resolve(ImageConfiguration(bundle: rootBundle));
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, _) {
      if (!done.isCompleted) done.complete();
      stream.removeListener(listener);
    },
    onError: (_, _) {
      if (!done.isCompleted) done.complete();
    },
  );
  stream.addListener(listener);
  return done.future.timeout(const Duration(seconds: 2), onTimeout: () {});
}

/// Bundled Inter and Noto fonts are SIL OFL 1.1; show their licences on the Flutter licences page.
void _registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in [
      ('Inter', 'OFL-Inter.txt'),
      ('Noto Sans', 'OFL-NotoSans.txt'),
      ('Noto Sans Telugu', 'OFL-NotoSansTelugu.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([family], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
}

/// Firebase (FCM + Crashlytics + Remote Config) is optional: it needs the FIREBASE_* build settings or
/// google-services.json / GoogleService-Info.plist, none of which are committed. Without them the app
/// runs normally on its built-in API address and push notifications are simply unavailable.
Future<bool> _initFirebase() async {
  if (!Env.firebaseEnabled) return false;
  try {
    await Firebase.initializeApp(
      options: Env.hasFirebaseOptions
          ? const FirebaseOptions(
              apiKey: Env.firebaseApiKey,
              appId: Env.firebaseAppId,
              messagingSenderId: Env.firebaseMessagingSenderId,
              projectId: Env.firebaseProjectId,
            )
          : null,
    );
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    return true;
  } catch (e) {
    debugPrint('Firebase not configured: $e');
    return false;
  }
}
