import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'env.dart';

/// Remote Config parameter holding the backend origin, e.g. `https://example.trycloudflare.com`.
const apiBaseUrlParameter = 'api_base_url';

/// Returns [candidate] as a clean origin (`https://host[:port]`, no trailing slash), or null when it is
/// not an acceptable backend address. Plain http is only accepted when [allowHttp] is true.
String? normaliseApiOrigin(String? candidate, {required bool allowHttp}) {
  final text = candidate?.trim() ?? '';
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
  if (uri.scheme != 'https' && !(allowHttp && uri.scheme == 'http')) return null;
  if ((uri.path.isNotEmpty && uri.path != '/') || uri.hasQuery || uri.hasFragment) return null;
  return uri.replace(path: '').toString();
}

/// Where the app can learn a newer backend address at run time.
abstract class ApiEndpointSource {
  /// The best address known right now (fetched if possible), or null for "use the built-in one".
  Future<String?> current();

  /// Addresses published while the app is running.
  Stream<String?> get updates;
}

/// Firebase Remote Config: the address can be changed in the Firebase console without a new APK.
class RemoteConfigEndpointSource implements ApiEndpointSource {
  RemoteConfigEndpointSource([FirebaseRemoteConfig? config]) : _config = config ?? FirebaseRemoteConfig.instance;
  final FirebaseRemoteConfig _config;

  /// Start-up waits at most this long for a fresh value; otherwise the last fetched one is used.
  static const startupWait = Duration(seconds: 4);

  @override
  Future<String?> current() async {
    try {
      await _config.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(minutes: 15),
        ),
      );
      await _config.setDefaults(const {apiBaseUrlParameter: ''});
      await _config.activate(); // value from the previous run, if any
      await _config.fetchAndActivate().timeout(startupWait);
    } catch (e) {
      debugPrint('Remote Config fetch skipped: $e'); // offline or slow: keep the last activated value
    }
    return _read();
  }

  @override
  Stream<String?> get updates =>
      _config.onConfigUpdated.where((u) => u.updatedKeys.contains(apiBaseUrlParameter)).asyncMap((_) async {
        await _config.activate();
        return _read();
      });

  String? _read() {
    try {
      return _config.getString(apiBaseUrlParameter);
    } catch (_) {
      return null;
    }
  }
}

/// The backend origin the app talks to. Starts from the value resolved in main() and follows
/// Remote Config updates while the app runs; invalid values are ignored.
class ApiBaseUrl extends Notifier<String> {
  ApiBaseUrl({required this.initial, this.source, bool? allowHttp}) : allowHttp = allowHttp ?? !Env.isProduction;

  final String initial;
  final ApiEndpointSource? source;
  final bool allowHttp;

  @override
  String build() {
    final updates = source?.updates.listen((value) {
      final origin = normaliseApiOrigin(value, allowHttp: allowHttp);
      if (origin != null && origin != state) state = origin;
    }, onError: (Object e) => debugPrint('Remote Config updates stopped: $e'));
    ref.onDispose(() => updates?.cancel());
    return initial;
  }
}

/// Overridden in main() with the address resolved at start-up and the Remote Config source.
final apiBaseUrlProvider = NotifierProvider<ApiBaseUrl, String>(() => ApiBaseUrl(initial: _builtInOrigin()));

/// Start-up: the Remote Config address when it is valid, otherwise the one built into the app.
Future<String> resolveApiBaseUrl(ApiEndpointSource? source, {bool? allowHttp}) async {
  final builtIn = _builtInOrigin();
  if (source == null) return builtIn;
  return normaliseApiOrigin(await source.current(), allowHttp: allowHttp ?? !Env.isProduction) ?? builtIn;
}

/// The address compiled into the app (trusted as given, so a local http backend still works in dev builds).
String _builtInOrigin() => normaliseApiOrigin(Env.apiBaseUrl, allowHttp: true) ?? Env.apiBaseUrl;
