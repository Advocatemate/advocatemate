import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_endpoint.dart';

/// Web pages the stores require the app to link to. They are served by the AdvocateMate server, so they
/// follow the server address the app is using (see [apiBaseUrlProvider]).
enum PublicPage {
  privacyPolicy('/privacy'),
  deleteAccount('/delete-account');

  const PublicPage(this.path);
  final String path;

  Uri uriFor(String apiOrigin) => Uri.parse(apiOrigin).replace(path: path);
}

final publicPageUriProvider = Provider.family<Uri, PublicPage>(
  (ref, page) => page.uriFor(ref.watch(apiBaseUrlProvider)),
);

/// Opens a link in the browser; returns false when nothing could open it. Overridden in tests.
final openExternalLinkProvider = Provider<Future<bool> Function(Uri)>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  },
);
