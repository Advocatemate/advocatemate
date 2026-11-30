import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_backend.dart';
import '../support/pump_app.dart';

/// ADVOCATE ONE (12345) in the fake backend: Court 3 item 1 (c1), Court 1 item 28.1 (c2), Court 3 item 59 (c3).
Future<TestDeps> _depsWithFavourite({bool second = false}) async {
  final deps = await makeDeps(signedIn: true);
  deps.backend.on('GET', '/favourites/advocates', (_) => [
        {'id': 'fa1', 'advocate_code': '12345', 'advocate_name': 'ADVOCATE ONE', 'created_at': '2026-11-18T10:00:00Z'},
        if (second)
          {'id': 'fa2', 'advocate_code': '67890', 'advocate_name': 'ADVOCATE TWO', 'created_at': '2026-11-18T10:00:00Z'},
      ]);
  deps.backend.on('GET', '/cause-list/advocate/67890', (r) => {
        'advocate_code': '67890',
        'advocate_name': 'ADVOCATE TWO',
        'list_date': r.queryParameters['date'],
        'date_offered_by_source': true,
        'total_cases': 1,
        'courts': [
          {
            'court_no': '3',
            'cases': [
              // the source gave no readable case number for this row
              {'item_no': '70', 'court_no': '3', 'list_type': 'Daily', 'raw_case': 'UNREADABLE ENTRY'},
            ]
          }
        ],
      });
  deps.backend.on('GET', '/live-courts', (_) => {
        'fetched_at': DateTime.now().toUtc().toIso8601String(),
        'age_seconds': 5,
        'stale': false,
        'is_current': true,
        'courts': [
          {'court_no': '1', 'state': 'in_progress', 'current_item': 'D-52', 'pending_serials': [], 'minutes_per_item': null},
          {'court_no': '3', 'state': 'in_progress', 'current_item': 'D-40', 'pending_serials': [], 'minutes_per_item': 0.5},
        ],
      });
  return deps;
}

double _y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

/// The case the app opened: the case-details request it made to the backend.
bool _opened(TestDeps deps, String caseId) => deps.backend.paths().any((p) => p.contains('/cases/$caseId'));

void main() {
  testWidgets('Home shows a compact card per favourite advocate; View Details opens the sorted list',
      (tester) async {
    final deps = await _depsWithFavourite();
    await pumpApp(tester, deps, goTo: '/');
    final card = find.byKey(const Key('homeFav-12345'));
    await tester.scrollUntilVisible(card, 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(find.descendant(of: card, matching: find.text('ADVOCATE ONE')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('3 matters · 2 courts')), findsOneWidget);
    // Courts in item-number order: item 1 is in Court 3, item 28.1 in Court 1.
    final c3 = find.descendant(of: card, matching: find.text('Court 3'));
    final c1 = find.descendant(of: card, matching: find.text('Court 1'));
    expect(tester.getTopLeft(c3).dx < tester.getTopLeft(c1).dx, isTrue);
    // No case list on Home, as in the reference.
    expect(find.descendant(of: card, matching: find.text('WP/11111/2026')), findsNothing);

    final details = find.byKey(const Key('homeFavDetails-12345'));
    await tester.ensureVisible(details);
    await tester.pumpAndSettle();
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.text('Sorted by item number across all courts'), findsOneWidget);
    expect(find.text('WP/11111/2026'), findsOneWidget);
  });

  testWidgets('Home shows an empty state without favourite advocates', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/');
    final empty = find.text('No favourite advocates yet. Add advocates in Favourites to see their cases here.');
    await tester.scrollUntilVisible(empty, 300, scrollable: find.byType(Scrollable).first);
    expect(empty, findsOneWidget);
  });

  testWidgets('Live: favourite advocates view, board table, and item numbers open the right case', (tester) async {
    final deps = await _depsWithFavourite(second: true);
    await pumpApp(tester, deps, goTo: '/live');
    expect(find.text('D-52'), findsOneWidget); // All courts view is unchanged and stays the default

    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveMonitoringBanner')), findsOneWidget);
    expect(find.textContaining('Live monitoring active · Refreshes every 45 seconds'), findsOneWidget);
    for (final h in ['Pri', 'Ct', 'Adv', 'Curr', 'Item', 'Ahd', 'ETA']) {
      expect(find.text(h), findsWidgets);
    }
    expect(find.byKey(const Key('liveFavSection-12345')), findsOneWidget);
    expect(find.byKey(const Key('liveFavSection-67890')), findsOneWidget);

    // Item 59 in Court 3 with the board at D-40: 18 items ahead, 19 x 0.5 min.
    final item59 = find.byKey(const Key('liveItem-3-D-59'));
    expect(item59, findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('10m'), findsOneWidget);
    // Court order is not item order: D-1 (Court 3), D-28.1 (Court 1), D-59 (Court 3).
    final y1 = _y(tester, find.byKey(const Key('liveItem-3-D-1')));
    final y2 = _y(tester, find.byKey(const Key('liveItem-1-D-28.1')));
    expect(y1 < y2 && y2 < _y(tester, item59), isTrue);

    // Filter to one advocate (its chip may start off-screen in the chip strip).
    final chip = find.byKey(const Key('liveFav-67890'), skipOffstage: false);
    await tester.dragUntilVisible(chip, find.byKey(const Key('liveFavAll')), const Offset(-150, 0));
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveFavSection-12345')), findsNothing);
    // No case behind this row: a message, not a wrong case or a crash.
    await tester.tap(find.byKey(const Key('liveItem-3-D-70')));
    await tester.pump();
    expect(find.text('Case details are not available for this item.'), findsOneWidget);
    expect(deps.backend.paths().where((p) => p.contains('/cases/') || p.contains('/case-details')), isEmpty);

    final all = find.byKey(const Key('liveFavAll'), skipOffstage: false);
    await tester.dragUntilVisible(all, chip, const Offset(150, 0));
    await tester.pumpAndSettle();
    await tester.tap(all);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('liveItem-3-D-59')));
    await tester.tap(find.byKey(const Key('liveItem-3-D-59')));
    await tester.pumpAndSettle();
    expect(_opened(deps, 'c3'), isTrue);
    expect(_opened(deps, 'c1') || _opened(deps, 'c2'), isFalse);
  });

  testWidgets('A favourite advocate\'s list is sorted by item number across courts', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/advocate/12345?date=2026-11-18');
    expect(find.text('Sorted by item number across all courts'), findsOneWidget);
    final y1 = _y(tester, find.text('WP/11111/2026'));
    final y2 = _y(tester, find.text('WP(PIL)/22/2025'));
    await tester.scrollUntilVisible(find.text('CMA/506/2012'), 200, scrollable: find.byType(Scrollable).last);
    expect(y1 < y2, isTrue);
    expect(_y(tester, find.text('WP(PIL)/22/2025')) < _y(tester, find.text('CMA/506/2012')), isTrue);
  });

  testWidgets('My own cause list stays court-wise', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/my-list');
    expect(find.text('Sorted by item number across all courts'), findsNothing);
  });

  testWidgets('Case Completed notifications are clearly marked', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/notifications', (_) => {
          'total': 2,
          'unread_count': 1,
          'items': [
            {
              'id': 'n2',
              'category': 'case_completed',
              'title': 'Case Completed',
              'body': 'WP/11111/2026 (ADVOCATE ONE) — Court 3, Item 1 has been completed.',
              'deep_link': 'advocatemate://cases/c1',
              'data': {'status': 'completed', 'case_id': 'c1', 'court_no': '3', 'item_no': '1'},
              'read': false,
              'created_at': '2026-11-30T09:30:00Z',
            },
            {
              'id': 'n1',
              'category': 'enrichment',
              'title': 'Case details updated',
              'body': 'Latest details for WP/11111/2026 are now available.',
              'deep_link': 'advocatemate://cases/c1',
              'data': {},
              'read': true,
              'created_at': '2026-11-18T09:30:00Z',
            },
          ],
        });
    await pumpApp(tester, deps, goTo: '/notifications');
    expect(find.byKey(const Key('caseCompletedChip')), findsOneWidget); // only on the completion
    expect(find.text('WP/11111/2026 (ADVOCATE ONE) — Court 3, Item 1 has been completed.'), findsOneWidget);
    expect(find.text('Case details updated'), findsOneWidget); // earlier notifications stay listed
    await tester.tap(find.byKey(const Key('notification-n2')));
    await tester.pumpAndSettle();
    expect(_opened(deps, 'c1'), isTrue);
  });
}
