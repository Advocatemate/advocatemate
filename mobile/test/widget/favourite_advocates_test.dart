import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:advocatemate/features/favourites/advocate_details_screen.dart';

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
          // Both courts are past these matters' items 28.1 and 1 but kept them back, so they stay listed.
          {'court_no': '1', 'state': 'in_progress', 'current_item': 'D-52', 'pending_serials': ['28.1'], 'minutes_per_item': null},
          {'court_no': '3', 'state': 'in_progress', 'current_item': 'D-40', 'kept_back': '1', 'pending_serials': ['1'], 'minutes_per_item': 0.5},
        ],
      });
  return deps;
}

double _y(WidgetTester tester, Finder f) => tester.getTopLeft(f).dy;

/// The case the app opened: the case-details request it made to the backend.
bool _opened(TestDeps deps, String caseId) => deps.backend.paths().any((p) => p.contains('/cases/$caseId'));

void main() {
  testWidgets('Home shows a compact card per favourite advocate; View Details opens the advocate details',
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
    expect(find.byType(AdvocateDetailsScreen), findsOneWidget);
    expect(find.text('3 matters across 1 publication'), findsOneWidget);
    expect(find.text('WP/11111/2026'), findsOneWidget);
  });

  testWidgets('Home shows an empty state without favourite advocates', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/');
    final empty = find.text('No favourite advocates yet. Add advocates in Favourites to see their cases here.');
    await tester.scrollUntilVisible(empty, 300, scrollable: find.byType(Scrollable).first);
    expect(empty, findsOneWidget);
  });

  testWidgets('Live Office: every favourite advocate in one table; items open the right case', (tester) async {
    final deps = await _depsWithFavourite(second: true);
    await pumpApp(tester, deps, goTo: '/live');
    expect(find.byKey(const Key('allCourtsTable')), findsOneWidget); // All courts, now a table
    expect(find.text('D-52'), findsOneWidget);

    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveOfficeTable')), findsOneWidget);
    expect(find.text('OFFICE · 4'), findsOneWidget);
    expect(find.textContaining('Live monitoring active · Refreshes every 10 seconds'), findsOneWidget);
    for (final h in ['Pri', 'Ct', 'Adv', 'Curr', 'Item', 'Ahd', 'ETA']) {
      expect(find.text(h), findsWidgets);
    }
    // One row per item, as on the reference's Office: by item number across courts and advocates:
    // D-1, D-28.1, D-59 (ADVOCATE ONE), D-70 (TWO).
    final ys = [
      for (final k in ['liveItem-3-D-1', 'liveItem-1-D-28.1', 'liveItem-3-D-59', 'liveItem-3-D-70'])
        _y(tester, find.byKey(Key(k))),
    ];
    expect(ys, [...ys]..sort());
    expect(ys.toSet().length, 4);
    expect(find.text('A O'), findsNWidgets(3));
    expect(find.text('A T'), findsOneWidget);
    // Item 59 in Court 3 with the board at D-40: 18 items ahead, 19 x 0.5 min.
    expect(find.text('18'), findsOneWidget);
    expect(find.text('10m'), findsOneWidget);

    // No case behind a row: a message, not a wrong case or a crash.
    await tester.tap(find.byKey(const Key('liveItem-3-D-70')));
    await tester.pump();
    expect(find.text('Case details are not available for this item.'), findsOneWidget);
    expect(deps.backend.paths().where((p) => p.contains('/cases/') || p.contains('/case-details')), isEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // One advocate's chip.
    final chip = find.byKey(const Key('liveFav-67890'), skipOffstage: false);
    await tester.dragUntilVisible(chip, find.byKey(const Key('liveOffice')), const Offset(-150, 0));
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveFavSection-67890')), findsOneWidget);
    expect(find.byKey(const Key('liveItem-3-D-59')), findsNothing);

    final office = find.byKey(const Key('liveOffice'), skipOffstage: false);
    await tester.dragUntilVisible(office, chip, const Offset(150, 0));
    await tester.pumpAndSettle();
    await tester.tap(office);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('liveItem-3-D-59')));
    await tester.tap(find.byKey(const Key('liveItem-3-D-59')));
    await tester.pumpAndSettle();
    expect(_opened(deps, 'c3'), isTrue);
    expect(_opened(deps, 'c1') || _opened(deps, 'c2'), isFalse);
  });

  testWidgets("One advocate's live table: one row per court with its items, no Adv column; items open their case",
      (tester) async {
    final deps = await _depsWithFavourite(second: true);
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    final chip = find.byKey(const Key('liveFav-12345'), skipOffstage: false);
    await tester.dragUntilVisible(chip, find.byKey(const Key('liveOffice')), const Offset(-100, 0));
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    final section = find.byKey(const Key('liveFavSection-12345'));
    expect(section, findsOneWidget);
    // ADVOCATE ONE: Court 3 (items 1 and 59) in one row, then Court 1 (28.1).
    expect(find.descendant(of: section, matching: find.text('D-1,')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('59')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('D-28.1')), findsOneWidget);
    expect(find.descendant(of: section, matching: find.text('Adv')), findsNothing);
    expect(_y(tester, find.byKey(const Key('liveItem-3-D-1'))), _y(tester, find.byKey(const Key('liveItem-3-D-59'))));
    expect(_y(tester, find.byKey(const Key('liveItem-3-D-1'))) < _y(tester, find.byKey(const Key('liveItem-1-D-28.1'))),
        isTrue);
    await tester.ensureVisible(find.byKey(const Key('liveItem-3-D-59')));
    await tester.tap(find.byKey(const Key('liveItem-3-D-59')));
    await tester.pumpAndSettle();
    expect(_opened(deps, 'c3'), isTrue);
    expect(_opened(deps, 'c1'), isFalse);
  });

  testWidgets('Live Office leaves out items the board confirmed completed, and weekly-list matters', (tester) async {
    final deps = await _depsWithFavourite();
    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': DateTime.now().toUtc().toIso8601String(), 'age_seconds': 5, 'stale': false, 'is_current': true,
          'courts': [
            {'court_no': '3', 'state': 'in_progress', 'current_item': 'D-40', 'pending_serials': [], 'completed_items': ['D-1']},
          ],
        });
    deps.backend.on('GET', '/cause-list/advocate/12345', (r) => {
          'advocate_code': '12345', 'advocate_name': 'ADVOCATE ONE', 'list_date': r.queryParameters['date'],
          'date_offered_by_source': true, 'total_cases': 3,
          'courts': [
            {'court_no': '3', 'cases': [
              {'item_no': '1', 'court_no': '3', 'list_type': 'Daily', 'raw_case': 'WP/11111/2026', 'case_number': 'WP/11111/2026', 'case_id': 'c1'},
              {'item_no': '59', 'court_no': '3', 'list_type': 'Daily', 'raw_case': 'CMA/506/2012', 'case_number': 'CMA/506/2012', 'case_id': 'c3'},
              {'item_no': '20', 'court_no': '3', 'list_type': 'Daily', 'raw_case': 'WP/20/2026', 'case_number': 'WP/20/2026', 'case_id': 'c20'},
            ]},
            {'court_no': '15', 'cases': [
              {'item_no': '4', 'court_no': '15', 'list_type': 'Weekly', 'raw_case': 'WP/9/2020', 'case_number': 'WP/9/2020', 'case_id': 'c9'},
            ]},
          ],
        });
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    expect(find.text('OFFICE · 2'), findsOneWidget);
    expect(find.byKey(const Key('liveItem-3-D-59')), findsOneWidget);
    expect(find.byKey(const Key('liveItem-3-D-1')), findsNothing); // completed
    // The court is past 20 without having shown it being heard: not confirmed completed, so it stays.
    expect(find.byKey(const Key('liveItem-3-D-20')), findsOneWidget);
    expect(find.byKey(const Key('liveItem-15-W-4')), findsNothing); // weekly list: not on the board
  });

  testWidgets('Custom alerts: add from the app bar, shown in their table, removed from the row sheet', (tester) async {
    final deps = await _depsWithFavourite();
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.byKey(const Key('customAlertButton')));
    await tester.pumpAndSettle();
    expect(find.text('Add Custom Alert'), findsOneWidget);
    await tester.tap(find.byKey(const Key('customAlertSave')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the item number exactly as shown, e.g. 36 or 24.1.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('customAlertItem')), '55');
    await tester.enterText(find.byKey(const Key('customAlertLabel')), 'Bail');
    await tester.tap(find.byKey(const Key('customAlertSave')));
    await tester.pumpAndSettle();
    expect(find.text('Custom alert saved.'), findsOneWidget);
    final post = deps.backend.requests.lastWhere((r) => r.method == 'POST' && r.uri.path.endsWith('/custom-alerts'));
    // for the hearing date (the fake publishes an earlier date and courts sit today: today)
    final today = DateTime.now().toIso8601String().substring(0, 10);
    expect(post.data, {'court_no': '1', 'item_no': '55', 'label': 'Bail', 'list_date': today});
    // Court 1 is at D-52: 2 items ahead.
    expect(find.text('CUSTOM ALERTS · 1'), findsOneWidget);
    expect(find.byKey(const Key('liveItem-1-D-55')), findsOneWidget);
    expect(find.text('Bail'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('liveItem-1-D-55')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deleteCustomAlert')));
    await tester.pumpAndSettle();
    expect(find.text('CUSTOM ALERTS · 0'), findsOneWidget);
    expect(find.byKey(const Key('liveItem-1-D-55')), findsNothing);
  });

  testWidgets('All courts table: a court row opens its daily cause list', (tester) async {
    final deps = await _depsWithFavourite();
    final c = await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.byKey(const ValueKey('courtRow-1')));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/court/D/1');
    expect(deps.backend.paths().any((p) => p.contains('/cause-list/court/1')), isTrue);
  });

  testWidgets('Tapping Curr shows what the court is hearing now: the main item and its sub-items', (tester) async {
    final deps = await _depsWithFavourite();
    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': DateTime.now().toUtc().toIso8601String(), 'age_seconds': 5, 'stale': false, 'is_current': true,
          'courts': [
            {'court_no': '3', 'state': 'in_progress', 'current_item': 'D-59', 'coram': 'SAMPLE JUDGE'},
            {'court_no': '21', 'state': 'not_in_session'},
          ],
        });
    final c = await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.byKey(const ValueKey<Object>(('curr', ValueKey<String>('courtRow-3')))));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/live'); // a sheet, not the court's list
    expect(find.text('Now in Court 3'), findsOneWidget);
    expect(find.text('Board shows D-59'), findsOneWidget);
    expect(find.text('WP/333/2017'), findsOneWidget); // item 59
    expect(find.text('WP/444/2018'), findsOneWidget); // item 59.1, heard along with 59
    expect(find.text('WP/11111/2026'), findsNothing); // item 1 is not running
    expect(find.text('PETITIONER GAMMA'), findsOneWidget);
    await tester.tap(find.text('WP/333/2017'));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cases/c4');
  });

  testWidgets('Tapping Curr of a court not in session says so', (tester) async {
    final deps = await _depsWithFavourite();
    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': DateTime.now().toUtc().toIso8601String(), 'age_seconds': 5, 'stale': false, 'is_current': true,
          'courts': [{'court_no': '21', 'state': 'not_in_session'}],
        });
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.byKey(const ValueKey<Object>(('curr', ValueKey<String>('courtRow-21')))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('currentItemNone')), findsOneWidget);
  });

  testWidgets('Live favourites say when today has no accepted publication', (tester) async {
    final deps = await _depsWithFavourite();
    final later = DateTime.now().add(const Duration(days: 2)).toIso8601String().substring(0, 10);
    deps.backend.on('GET', '/cause-list/status', (_) => {
          'list_date': later, 'fetched_at': '2026-11-18T09:00:00Z', 'stale': false, 'summary': {}, 'courts': [],
        });
    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': DateTime.now().toUtc().toIso8601String(), 'age_seconds': 5, 'stale': false, 'is_current': true,
          'courts': [{'court_no': '21', 'state': 'not_in_session'}],
        });
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    expect(find.text("Waiting for an accepted official publication for today's IST hearing date"), findsOneWidget);
    await tester.tap(find.byKey(const Key('liveAlerts')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveWaitingPublication')), findsOneWidget); // on every favourites view
  });

  testWidgets('Live favourites: no waiting banner while courts sit today', (tester) async {
    final deps = await _depsWithFavourite();
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveWaitingPublication')), findsNothing);
  });

  testWidgets('Custom alerts show the listed case: case number, Petitioner vs Respondent, advocates, bench', (tester) async {
    final deps = await _depsWithFavourite();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    deps.backend.on('GET', '/custom-alerts', (r) => [
          {
            'id': 'al1', 'list_date': today, 'court_no': '1', 'list_prefix': 'D', 'item_no': '55', 'label': 'Bail',
            'created_at': '2026-11-30T10:00:00Z', 'bench': 'THE HONOURABLE SRI JUSTICE A', 'cause_list_synced': true,
            'cases': [
              {'item_no': '55', 'case_id': 'c1', 'case_number': 'WP/12345/2026', 'petitioner': 'RAMA RAO',
                'respondent': 'STATE OF AP', 'petitioner_advocates': ['ADVOCATE ONE'], 'respondent_advocates': ['GP FOR REVENUE'],
                'tracked_advocates': ['ADVOCATE ONE']},
            ],
          },
          {'id': 'al2', 'list_date': today, 'court_no': '1', 'list_prefix': 'D', 'item_no': '80', 'created_at': '2026-11-30T10:00:00Z'},
        ]);
    final c = await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('liveAlerts')));
    await tester.pumpAndSettle();
    expect(find.text('Bail · WP/12345/2026'), findsOneWidget);
    // the alerts were asked for the hearing date
    expect(deps.backend.requests.any((r) => r.uri.path.endsWith('/custom-alerts') && r.uri.queryParameters['date'] == today), isTrue);

    await tester.tap(find.byKey(const Key('liveItem-1-D-55')));
    await tester.pumpAndSettle();
    expect(find.text('Custom Alert Details'), findsOneWidget);
    expect(find.text('THE HONOURABLE SRI JUSTICE A'), findsOneWidget);
    expect(find.text('RAMA RAO'), findsOneWidget);
    expect(find.text('vs STATE OF AP'), findsOneWidget);
    expect(find.textContaining('Tracked advocate: ADVOCATE ONE'), findsOneWidget);
    await tester.tap(find.text('WP/12345/2026'));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cases/c1');

    // An alert at an item the synced cause list does not have says so instead of inventing details.
    routerOf(c).go('/live');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('liveItem-1-D-80')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('customAlertNoCases')), findsOneWidget);
  });

  testWidgets('Cause List tab: a card per advocate with counts, PDF and View Cause List, then the tools',
      (tester) async {
    final deps = await _depsWithFavourite(second: true);
    final c = await pumpApp(tester, deps, goTo: '/my-list');
    expect(find.byKey(const Key('causeListCard-12345')), findsOneWidget); // my own (also a favourite: once)
    expect(find.byKey(const Key('causeListCard-67890')), findsOneWidget);
    final mine = find.byKey(const Key('causeListCard-12345'));
    // ADVOCATE ONE's daily list: items 1 and 59 (Court 3), 28.1 (Court 1).
    expect(find.descendant(of: mine, matching: find.text('3 matters')), findsOneWidget);
    expect(find.descendant(of: mine, matching: find.text('2 courts')), findsOneWidget);
    expect(find.descendant(of: mine, matching: find.text('First: Court 3 · Item 1')), findsOneWidget);
    expect(find.textContaining('Select an advocate to view only their cause list'), findsOneWidget);

    await tester.tap(find.byKey(const Key('causeListView-67890')));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/advocate/67890');
    expect(routerOf(c).state.uri.queryParameters['date'], isNotNull);
    routerOf(c).go('/my-list');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('causeListPdf-12345')));
    await tester.pump();
    expect(routerOf(c).state.uri.path, '/pdf');
    expect(routerOf(c).state.uri.queryParameters, containsPair('advocate', '12345'));
    expect(routerOf(c).state.uri.queryParameters, containsPair('kind', 'office'));
    // titled as the advocate's cause list, not "Weekly list PDF"
    await tester.pump(const Duration(milliseconds: 600)); // page transition
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Cause List PDF')), findsOneWidget);
    expect(find.text('Weekly list PDF'), findsNothing);
    routerOf(c).go('/my-list');
    await tester.pumpAndSettle();

    final list = find.byKey(const Key('causeListTab'));
    // the lists under More are tools here too, each opening its list
    for (final (key, path) in [
      ('toolDaily', '/cause-list/daily'),
      ('toolSupplementary', '/cause-list/supplementary'),
      ('toolPassedOver', '/cause-list/passed-over'),
    ]) {
      await tester.scrollUntilVisible(find.byKey(Key(key)), 200,
          scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(routerOf(c).state.uri.path, path);
      routerOf(c).go('/my-list');
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.byKey(const Key('toolDownload')), 200,
        scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
    await tester.tap(find.byKey(const Key('toolAdvance')));
    await tester.pumpAndSettle();
    expect(deps.openedLinks.single.toString(), 'https://aphc.gov.in/Hcdbs/searchdates.action');
    await tester.tap(find.byKey(const Key('toolWeekly')));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cause-list/weekly');
    routerOf(c).go('/my-list');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('toolDownload')), 200,
        scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
    await tester.tap(find.byKey(const Key('toolDownload')));
    await tester.pump();
    expect(routerOf(c).state.uri.toString(), '/pdf?kind=weekly');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Weekly list PDF')), findsOneWidget);
  });

  testWidgets('Home: pending courts are the court numbers only', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/cause-list/status', (_) => {
          'list_date': '2026-11-18', 'fetched_at': '2026-11-18T03:00:00Z', 'stale': false, 'summary': {},
          'courts': [{'court_no': '17', 'coram': 'THE HONOURABLE SRI JUSTICE D', 'status': 'NOT UPLOADED'}],
          'monitoring': {
            'configured_courts': 35, 'observed': 1, 'uploaded': 0, 'pending': 1, 'not_sitting': 0, 'not_observed': 34,
            'pending_courts': ['17'], 'not_sitting_courts': [], 'not_observed_courts': [],
          },
        });
    await pumpApp(tester, deps, goTo: '/');
    final chip = find.byKey(const Key('mon-pendingCourt-17'));
    await tester.scrollUntilVisible(chip, 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: chip, matching: find.text('Court 17')), findsOneWidget);
    expect(find.text('Pending among observed (1)'), findsOneWidget);
    expect(find.text('THE HONOURABLE SRI JUSTICE D'), findsNothing); // no judge or upload status (as the reference)
    expect(find.textContaining('Upload status'), findsNothing);
  });

  testWidgets('Home: tracked matters today and the Office PDF', (tester) async {
    final deps = await _depsWithFavourite(second: true);
    await pumpApp(tester, deps, goTo: '/');
    // ADVOCATE ONE: 3 daily matters; ADVOCATE TWO: 1.
    expect(find.text('You have 4 tracked matters today.'), findsOneWidget);
    final pdf = find.byKey(const Key('officePdfButton'));
    await tester.scrollUntilVisible(pdf, 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(pdf);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The office PDF viewer opens, labelled as generated (not an official court document).
    expect(find.byKey(const Key('generatedNotice')), findsOneWidget);
  });

  testWidgets('Advocate details: categories with counts, courts by earliest item, judges, Petitioner vs Respondent',
      (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/cause-list/advocate/12345', (r) => {
          'advocate_code': '12345',
          'advocate_name': 'ADVOCATE ONE',
          'list_date': r.queryParameters['date'],
          'date_offered_by_source': true,
          'total_cases': 5,
          'courts': [
            {
              'court_no': '4',
              'bench': 'THE HONOURABLE SRI JUSTICE A AND THE HONOURABLE SRI JUSTICE B',
              'judges': ['THE HONOURABLE SRI JUSTICE A', 'THE HONOURABLE SRI JUSTICE B'],
              'cases': [
                {'item_no': '42', 'court_no': '4', 'list_type': 'Daily', 'raw_case': 'WP/4/2026', 'case_number': 'WP/4/2026',
                  'case_id': 'c1', 'petitioner': 'RAMA RAO', 'respondent': 'STATE OF AP'},
                // the same matter twice from the source: shown once
                {'item_no': '42', 'court_no': '4', 'list_type': 'Daily', 'raw_case': 'WP/4/2026', 'case_number': 'WP/4/2026',
                  'case_id': 'c1', 'petitioner': 'RAMA RAO', 'respondent': 'STATE OF AP'},
              ]
            },
            {
              'court_no': '6',
              'bench': 'THE HONOURABLE SRI JUSTICE C',
              'judges': ['THE HONOURABLE SRI JUSTICE C'],
              'sitting_notes': ['To be Heard on Wednesday The 18th day of November 2026(AT 10:30 AM - PROCEEDINGS THROUGH HYBRID MODE)'],
              'sitting_time': '10:30 AM',
              'proceeding_mode': 'Hybrid Mode',
              'cases': [
                {'item_no': '35', 'court_no': '6', 'list_type': 'Daily', 'raw_case': 'WP/66/2026', 'case_number': 'WP/66/2026',
                  'stage': 'INTERLOCUTORY'},
                {'item_no': '30', 'court_no': '6', 'list_type': 'Daily', 'raw_case': 'WP/60/2026', 'case_number': 'WP/60/2026'},
              ]
            },
            {
              'court_no': '15',
              'cases': [
                {'item_no': '9', 'court_no': '15', 'list_type': 'Weekly', 'raw_case': 'CRP/15/2026', 'case_number': 'CRP/15/2026'},
              ]
            },
          ],
        });
    await pumpApp(tester, deps, goTo: '/advocate/12345?date=2026-11-18');
    expect(find.text('4 matters across 2 publications'), findsOneWidget);
    expect(find.text('Daily · 3 matters'), findsOneWidget);
    expect(find.text('Weekly · 1 matter'), findsOneWidget);
    expect(find.textContaining('Supplementary'), findsNothing); // only the publications it is listed in
    // The header card counts the selected publication (Daily: 3 matters in 2 courts).
    final header = find.byKey(const Key('advHeaderCard'));
    expect(find.descendant(of: header, matching: find.text('3 matters')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.text('2 courts')), findsOneWidget);
    expect(find.descendant(of: header, matching: find.byKey(const Key('advCauseListPdf'))), findsOneWidget);
    // Daily first: courts by earliest item (Court 6 item 30 first, then Court 4 item 42 further along).
    final c6 = find.byKey(const Key('advCourt-6'));
    final c4 = find.byKey(const Key('advCourt-4'));
    expect(find.descendant(of: c6, matching: find.text('Earliest item 30')), findsOneWidget);
    final strip = find.descendant(of: find.byKey(const Key('advCourts')), matching: find.byType(Scrollable));
    expect(c6, findsOneWidget);
    await tester.scrollUntilVisible(c4, 150, scrollable: strip);
    expect(tester.getTopLeft(c6).dx < tester.getTopLeft(c4).dx, isTrue);
    await tester.scrollUntilVisible(c6, -150, scrollable: strip);
    final card = find.byKey(const Key('advCourtCard-6'));
    expect(find.descendant(of: card, matching: find.text('Single Bench')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('THE HONOURABLE SRI JUSTICE C')), findsOneWidget);
    // Sitting time and mode come from the court's own list; nothing live on a day that is not today.
    for (final fact in ['10:30 AM', 'Hybrid Mode', 'Court is available.', 'Current item Unavailable', 'Matched matters 2',
        'Earliest listed item 30']) {
      expect(find.descendant(of: card, matching: find.text(fact)), findsOneWidget, reason: fact);
    }
    expect(find.text('Suggested action: Check live status'), findsOneWidget);
    // Matters under the list's headings: item 30 has none, item 35 is under INTERLOCUTORY.
    expect(find.descendant(of: card, matching: find.text('Heading unavailable')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('INTERLOCUTORY')), findsOneWidget);
    expect(find.descendant(of: card, matching: find.text('Independent matters')), findsNWidgets(2));
    // Court 6's matters in item order: 30 then 35.
    final list = find.ancestor(of: find.byKey(const Key('advHeaderCard')), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('WP/66/2026'), 200, scrollable: list);
    expect(_y(tester, find.text('WP/60/2026')) < _y(tester, find.text('WP/66/2026')), isTrue);

    // Sitting Note and Court Info tabs.
    Future<void> openTab(String name) async {
      final tab = find.byKey(Key('advTab-$name'));
      await tester.ensureVisible(tab); // the test font makes the chips wide: bring it on screen both ways
      await tester.pumpAndSettle();
      await tester.tap(tab, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    await openTab('sittingNote');
    expect(find.textContaining('(AT 10:30 AM - PROCEEDINGS THROUGH HYBRID MODE)'), findsOneWidget);
    expect(find.text('WP/60/2026'), findsNothing);
    await openTab('courtInfo');
    final info = find.byKey(const Key('advCourtInfo'));
    for (final v in ['Bench type', 'Single Bench', 'Official list heading', 'Sitting time', 'Proceeding mode',
        'Proceed to this court based on item priority.']) {
      expect(find.descendant(of: info, matching: find.text(v)), findsOneWidget, reason: v);
    }

    await tester.scrollUntilVisible(find.byKey(const Key('advCourts')), -200, scrollable: list);
    await tester.scrollUntilVisible(c4, 150, scrollable: strip);
    await tester.tapAt(tester.getTopLeft(c4) + const Offset(8, 8)); // the test font makes the chip wider than the screen
    await tester.pumpAndSettle();
    final card4 = find.byKey(const Key('advCourtCard-4'));
    expect(find.descendant(of: card4, matching: find.text('Division Bench')), findsOneWidget);
    expect(find.descendant(of: card4, matching: find.text('THE HONOURABLE SRI JUSTICE B')), findsOneWidget);
    expect(find.byKey(const Key('advCourtCases')), findsOneWidget); // a new court opens on its Cases
    // no sitting note synced for Court 4: no time or mode shown, nothing invented
    expect(find.descendant(of: card4, matching: find.text('10:30 AM')), findsNothing);
    await tester.scrollUntilVisible(find.text('WP/4/2026'), 200, scrollable: list);
    expect(find.text('WP/4/2026'), findsOneWidget); // once
    expect(find.text('RAMA RAO'), findsOneWidget);
    expect(find.text('vs STATE OF AP'), findsOneWidget);
    await tester.tap(find.text('WP/4/2026'));
    await tester.pumpAndSettle();
    expect(_opened(deps, 'c1'), isTrue);
  });

  testWidgets('Advocate details: the weekly list shows its own court', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/cause-list/advocate/12345', (r) => {
          'advocate_code': '12345', 'advocate_name': 'ADVOCATE ONE', 'list_date': r.queryParameters['date'],
          'date_offered_by_source': true, 'total_cases': 2,
          'courts': [
            {'court_no': '2', 'cases': [
              {'item_no': '5', 'court_no': '2', 'list_type': 'Daily', 'raw_case': 'WP/2/2026', 'case_number': 'WP/2/2026'},
            ]},
            {'court_no': '15', 'cases': [
              {'item_no': '9', 'court_no': '15', 'list_type': 'Weekly', 'raw_case': 'CRP/15/2026', 'case_number': 'CRP/15/2026'},
            ]},
          ],
        });
    await pumpApp(tester, deps, goTo: '/advocate/12345?date=2026-11-18');
    await tester.tap(find.byKey(const Key('advCategory-weekly')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('advCourt-15')), findsOneWidget);
    expect(find.byKey(const Key('advCourt-2')), findsNothing);
    expect(find.text('Weekly Cause List'), findsOneWidget);
    expect(find.byKey(const Key('advBenchMissing')), findsOneWidget); // no bench published: said so, nothing invented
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
