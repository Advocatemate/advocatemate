import 'package:advocatemate/core/external_links.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_backend.dart';
import '../support/pump_app.dart';

void main() {
  test('the store pages live on the server the app talks to', () {
    expect(
      PublicPage.privacyPolicy.uriFor('https://209-38-125-138.sslip.io').toString(),
      'https://209-38-125-138.sslip.io/privacy',
    );
    expect(
      PublicPage.deleteAccount.uriFor('https://api.example.in').toString(),
      'https://api.example.in/delete-account',
    );
  });

  Future<void> tapRow(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('settings opens the privacy policy and the account deletion page in the browser', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/settings');

    await tapRow(tester, 'Privacy policy');
    await tapRow(tester, 'Delete account');
    expect(deps.openedLinks.map((u) => u.path), ['/privacy', '/delete-account']);
    expect(deps.openedLinks.every((u) => u.scheme == 'https' || u.scheme == 'http'), isTrue);
    expect(find.textContaining('Could not open the page'), findsNothing);
  });

  testWidgets('with no browser the page address is shown instead', (tester) async {
    final deps = await makeDeps(signedIn: true)
      ..linksOpen = false;
    await pumpApp(tester, deps, goTo: '/settings');

    await tapRow(tester, 'Privacy policy');
    expect(find.textContaining('Could not open the page'), findsOneWidget);
    expect(find.textContaining('/privacy'), findsOneWidget);
  });
}
