import 'package:advocatemate/features/dashboard/cause_list_monitoring_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_backend.dart';
import '../support/pump_app.dart';

Future<void> _show(WidgetTester tester, Finder f) async {
  await tester.scrollUntilVisible(f, 250, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Additional Case Details: sections open, empty ones say so, orders and connected cases open', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps, goTo: '/cases/c1');
    await _show(tester, find.byKey(const Key('acd-prayer')));
    await tester.tap(find.byKey(const Key('acd-prayer')));
    await tester.pumpAndSettle();
    expect(find.text('pleased to issue a Writ of Mandamus (sample prayer)'), findsOneWidget);

    await _show(tester, find.byKey(const Key('acd-iaSr')));
    await tester.tap(find.byKey(const Key('acd-iaSr')));
    await tester.pumpAndSettle();
    expect(find.text('Details not provided'), findsOneWidget);

    await _show(tester, find.byKey(const Key('acd-orders')));
    await tester.tap(find.byKey(const Key('acd-orders')));
    await tester.pumpAndSettle();
    await _show(tester, find.text('View order'));
    await tester.tap(find.text('View order'));
    await tester.pumpAndSettle();
    expect(deps.openedLinks.single.toString(), 'https://aphc.gov.in/hcorders/2026/206300111112026_1.pdf');

    await _show(tester, find.byKey(const Key('acd-connected')));
    await tester.tap(find.byKey(const Key('acd-connected')));
    await tester.pumpAndSettle();
    await _show(tester, find.widgetWithText(TextButton, 'Case details'));
    await tester.tap(find.widgetWithText(TextButton, 'Case details'));
    // The next case is still being fetched, so its spinner never settles.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(routerOf(c).state.uri.toString(), contains('11112'));
  });

  testWidgets('a source failure shows Retry and keeps the rest of the page', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final good = deps.backend.routes['POST /cases/c1/official-details']!;
    deps.backend.on('POST', '/cases/c1/official-details', (_) => apiError(502, 'upstream_timeout', 'slow'));
    await pumpApp(tester, deps, goTo: '/cases/c1');
    await _show(tester, find.byKey(const Key('acd-error')));
    expect(find.text('Parties'), findsWidgets);
    deps.backend.on('POST', '/cases/c1/official-details', good);
    await tester.tap(find.descendant(of: find.byKey(const Key('acd-error')), matching: find.text('Retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('acd-prayer')), findsOneWidget);
  });

  testWidgets('Curr with one case only opens that case directly', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': DateTime.now().toUtc().toIso8601String(), 'age_seconds': 5, 'stale': false, 'is_current': true,
          'courts': [{'court_no': '3', 'state': 'in_progress', 'current_item': 'D-1', 'coram': 'SAMPLE JUDGE'}],
        });
    final c = await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.byKey(const ValueKey<Object>(('curr', ValueKey<String>('courtRow-3')))));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cases/c1');
    expect(find.byKey(const Key('currentItemSheet')), findsNothing);
  });

  testWidgets('Home follows the server: the date changes and new uploads read the matters again', (tester) async {
    final deps = await makeDeps(signedIn: true);
    var date = '2026-11-18', uploaded = 1;
    deps.backend.on('GET', '/cause-list/status', (_) => {
          'list_date': date, 'fetched_at': '2026-11-18T10:45:00Z', 'next_check_at': '2026-11-18T10:46:00Z', 'stale': false,
          'summary': {}, 'courts': [], 'monitoring': {'configured_courts': 35, 'observed': 2, 'uploaded': uploaded},
        });
    await pumpApp(tester, deps, goTo: '/');
    int lists() => deps.backend.paths().where((p) => p.contains('/cause-list/advocate/12345')).length;
    final before = lists();
    expect(find.textContaining('Next check:'), findsOneWidget);
    uploaded = 2;
    await tester.pump(const CauseListMonitoringCard().refreshInterval);
    await tester.pumpAndSettle();
    expect(lists(), before + 1);
    date = '2026-11-19';
    await tester.pump(const CauseListMonitoringCard().refreshInterval);
    await tester.pumpAndSettle();
    expect(find.text('Hearing date: 19 November 2026'), findsOneWidget);
  });
}
