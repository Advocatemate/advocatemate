import 'package:advocatemate/features/notifications/push_service.dart';
import 'package:advocatemate/routing/app_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_backend.dart';
import '../support/pump_app.dart';

void main() {
  test('pushes for one matter share a notification id, so each update replaces the last', () {
    const tag = 'm:2026-12-03:5:D-36';
    expect(notificationIdFor(tag, 'msg-1'), notificationIdFor(tag, 'msg-2'));
    expect(notificationIdFor(tag, 'x'), isNot(notificationIdFor('m:2026-12-03:5:D-37', 'x')));
    expect(notificationIdFor(null, 'msg-1'), isNot(notificationIdFor(null, 'msg-2')));
    expect(notificationIdFor(tag, null), greaterThanOrEqualTo(0));
  });

  test('backend deep links open the right screens', () {
    expect(deepLinkToLocation('advocatemate://cases/c1'), '/cases/c1');
    expect(deepLinkToLocation('advocatemate://live'), '/live');
    expect(deepLinkToLocation('advocatemate://cause-list/advocate/12345?date=2026-12-03'), '/advocate/12345?date=2026-12-03');
    expect(deepLinkToLocation('https://example.com/cases/c1'), isNull); // only the app's own scheme
  });

  testWidgets('settings: every notification category can be switched off on its own', (tester) async {
    final deps = await makeDeps(signedIn: true);
    Map<String, Object?>? saved;
    deps.backend.on('GET', '/notifications/preferences', (_) => {
          'cause_list_publication': true, 'favourite_advocates': true, 'case_updates': true, 'court_board': true,
          'enrichment': true, 'announcements': true, 'case_completion': true, 'matter_clash': true,
        });
    deps.backend.on('PUT', '/notifications/preferences', (r) => saved = Map<String, Object?>.from(r.data as Map));
    await pumpApp(tester, deps, goTo: '/settings');

    for (final label in [
      'Live court notifications',
      'Favourite advocate notifications',
      'Case progress notifications',
      'Case completion notifications',
      'Matter clash notifications',
      'Case upload notifications',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(label), findsOneWidget, reason: label);
    }

    final clash = find.ancestor(of: find.text('Matter clash notifications'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: clash, matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(saved?['matter_clash'], false);
    expect(saved?['case_completion'], true); // the others are unchanged
    expect(saved?['court_board'], true);
  });
}
