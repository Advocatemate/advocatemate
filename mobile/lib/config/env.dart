/// Build-time configuration via --dart-define (see docs/ANDROID_RELEASE.md).
///
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000 --dart-define=APP_ENV=development
class Env {
  const Env._();

  static const appEnv = String.fromEnvironment('APP_ENV', defaultValue: 'development');

  /// Backend origin. Android emulator reaches the host machine at 10.0.2.2.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');

  /// Firebase is only initialised when the platform config files are present
  /// and this flag is set (they are not committed to the repository).
  static const firebaseEnabled = bool.fromEnvironment('FIREBASE_ENABLED', defaultValue: false);

  /// With Firebase on, take the backend address from Remote Config (default). Test builds that must stay on
  /// their built-in API_BASE_URL (e.g. a local test server) pass --dart-define=REMOTE_API_ADDRESS=false.
  static const remoteApiAddress = bool.fromEnvironment('REMOTE_API_ADDRESS', defaultValue: true);

  /// Firebase app settings for builds without google-services.json (values from that file; not secrets).
  /// When all four are set, Firebase is initialised from them instead of the Gradle-generated resources.
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const firebaseMessagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get hasFirebaseOptions =>
      [firebaseApiKey, firebaseAppId, firebaseMessagingSenderId, firebaseProjectId].every((v) => v.isNotEmpty);

  /// Google Sign-In: the backend's Web OAuth client ID (ID tokens are issued for it and the
  /// backend checks the audience) and, on iOS, the iOS OAuth client ID. Not secrets.
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const googleIosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  static bool get isProduction => appEnv == 'production';

  static String get apiPrefix => apiPrefixFor(apiBaseUrl);

  /// API root for a backend origin (the built-in [apiBaseUrl] or one from Remote Config).
  static String apiPrefixFor(String origin) => '$origin/api/v1';
}
