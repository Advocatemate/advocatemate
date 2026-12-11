// Renders the new screens to PNG with the app's real fonts and icons, on the fake backend's test data.
// Not part of the regular suite: run with `flutter test test_screenshots/feature_screenshots_test.dart`.
// Output: build/feature_screenshots/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/fake_backend.dart';
import '../test/support/pump_app.dart';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> assets) async {
    final loader = FontLoader(name);
    for (final a in assets) {
      loader.addFont(rootBundle.load(a));
    }
    await loader.load();
  }

  await family('Inter', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/Inter-$w.ttf']);
  await family('NotoSans', [for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/NotoSans-$w.ttf']);
  await family('packages/lucide_icons_flutter/Lucide', ['packages/lucide_icons_flutter/assets/lucide.ttf']);
}

Future<void> _shot(WidgetTester tester, String name) async {
  // let asset images decode, then settle
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await tester.pumpAndSettle();
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final dpr = tester.view.devicePixelRatio;
  final bytes = await tester.runAsync(() async {
    // The root layer already scales by the device pixel ratio: capture its physical bounds 1:1.
    final image = await layer.toImage(Offset.zero & (view.size * dpr), pixelRatio: 1);
    return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  });
  final f = File('build/feature_screenshots/$name.png')..createSync(recursive: true);
  f.writeAsBytesSync(bytes!);
}

Future<TestDeps> _deps({String theme = 'light'}) async {
  final deps = await makeDeps(signedIn: true);
  await deps.prefs.setThemeMode(theme == 'dark' ? ThemeMode.dark : ThemeMode.light);
  final b = deps.backend;
  b.on('GET', '/favourites/advocates', (_) => [
        {'id': 'fa1', 'advocate_code': '12345', 'advocate_name': 'ADVOCATE ONE', 'created_at': '2026-11-18T10:00:00Z'},
        {'id': 'fa2', 'advocate_code': '67890', 'advocate_name': 'ADVOCATE TWO SAMPLE', 'created_at': '2026-11-18T10:00:00Z'},
      ]);
  b.on('GET', '/cause-list/advocate/67890', (r) => {
        'advocate_code': '67890',
        'advocate_name': 'ADVOCATE TWO SAMPLE',
        'list_date': r.queryParameters['date'],
        'date_offered_by_source': true,
        'total_cases': 3,
        'courts': [
          {
            'court_no': '19',
            'cases': [
              {'item_no': '91', 'court_no': '19', 'list_type': 'Daily', 'raw_case': 'WP/7001/2025', 'case_number': 'WP/7001/2025',
                'case_id': 'c7', 'petitioner': 'PETITIONER SIGMA', 'respondent': 'THE STATE OF ANDHRA PRADESH'},
            ]
          },
          {
            'court_no': '5',
            'cases': [
              {'item_no': '76', 'court_no': '5', 'list_type': 'Daily', 'raw_case': 'CRP/310/2024', 'case_number': 'CRP/310/2024',
                'case_id': 'c8', 'petitioner': 'PETITIONER TAU', 'respondent': 'RESPONDENT TAU'},
              {'item_no': '6', 'court_no': '5', 'list_type': 'Daily', 'raw_case': 'WA/88/2026', 'case_number': 'WA/88/2026',
                'case_id': 'c9', 'petitioner': 'PETITIONER UPSILON', 'respondent': 'RESPONDENT UPSILON'},
              // Several items in one court: one row, "D-76, 156, 187, 187.1", as on the reference display.
              for (final item in ['156', '187', '187.1', '209', for (var i = 2; i <= 10; i++) '209.$i', '209.15'])
                {'item_no': item, 'court_no': '5', 'list_type': 'Daily', 'raw_case': 'WP/$item/2025', 'case_number': 'WP/$item/2025',
                  'case_id': 'c5-$item', 'petitioner': 'PETITIONER PHI', 'respondent': 'RESPONDENT PHI'},
            ]
          },
        ],
      });
  b.on('GET', '/live-courts', (_) => {
        'fetched_at': DateTime.now().toUtc().toIso8601String(),
        'age_seconds': 5,
        'stale': false,
        'is_current': true,
        'source': 'aphc.gov.in/Hcdbs/displaytext.jsp',
        'courts': [
          {'court_no': '1', 'state': 'in_progress', 'current_item': 'D-24', 'pending_serials': [], 'coram': 'DB-I', 'minutes_per_item': 0.4},
          {'court_no': '3', 'state': 'in_progress', 'current_item': 'D-1', 'pending_serials': [], 'minutes_per_item': 0.6},
          {'court_no': '5', 'state': 'in_progress', 'current_item': 'D-41', 'pending_serials': [], 'minutes_per_item': 0.35},
          {'court_no': '19', 'state': 'in_progress', 'current_item': 'D-61', 'kept_back': '12', 'pending_serials': ['12'], 'minutes_per_item': 0.25},
          {'court_no': '21', 'state': 'not_in_session', 'pending_serials': []},
        ],
      });
  b.on('GET', '/notifications', (_) => {
        'total': 3,
        'unread_count': 2,
        'items': [
          {'id': 'n3', 'category': 'case_completed', 'title': 'Case Completed',
            'body': 'WP/11111/2026 (ADVOCATE ONE) — Court 3, Item 1 has been completed.',
            'deep_link': 'advocatemate://cases/c1', 'data': {'status': 'completed'}, 'read': false,
            'created_at': DateTime.now().toUtc().subtract(const Duration(minutes: 4)).toIso8601String()},
          {'id': 'n2', 'category': 'case_completed', 'title': 'Case Completed',
            'body': 'WA/88/2026 (ADVOCATE TWO SAMPLE) — Court 5, Item 6 has been completed.',
            'deep_link': 'advocatemate://cases/c9', 'data': {'status': 'completed'}, 'read': false,
            'created_at': DateTime.now().toUtc().subtract(const Duration(minutes: 31)).toIso8601String()},
          {'id': 'n1', 'category': 'favourite_advocate', 'title': 'Favourite advocate listed',
            'body': 'Advocate 12345 has 3 listed matter(s) on 30-11-2026.', 'deep_link': null, 'data': {}, 'read': true,
            'created_at': '2026-11-29T15:30:00Z'},
        ],
      });
  return deps;
}

void main() {
  setUpAll(_loadFonts);

  for (final theme in ['light', 'dark']) {
    testWidgets('home ($theme)', (tester) async {
      final deps = await _deps(theme: theme);
      await pumpApp(tester, deps, goTo: '/');
      tester.view.physicalSize = Size(1080, 2340 * 2.25);
      await tester.pumpAndSettle();
      await _shot(tester, '1_home_full_$theme');
    });
  }

  testWidgets('advocate code page', (tester) async {
    final deps = await makeDeps();
    await pumpApp(tester, deps);
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await _shot(tester, '9_advocate_code_page');
  });

  testWidgets('monitoring card', (tester) async {
    final deps = await _deps();
    deps.backend.on('GET', '/cause-list/status', (_) => {
          'list_date': '2026-12-08', 'fetched_at': DateTime.now().toUtc().toIso8601String(), 'stale': false,
          'summary': {'UPLOADED': 27, 'ON LEAVE': 1}, 'courts': [],
          'monitoring': {
            'configured_courts': 35, 'observed': 28, 'uploaded': 27, 'pending': 0, 'not_sitting': 1, 'not_observed': 7,
            'pending_courts': [], 'not_sitting_courts': ['5'],
            'not_observed_courts': ['8', '14', '21', '25', '26', '27', '31'],
          },
        });
    await pumpApp(tester, deps, goTo: '/');
    await tester.scrollUntilVisible(find.byKey(const Key('causeListMonitoringCard')), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await _shot(tester, '8_cause_list_monitoring');
  });

  testWidgets('home favourites section', (tester) async {
    final deps = await _deps();
    await pumpApp(tester, deps, goTo: '/');
    await tester.scrollUntilVisible(find.byKey(const Key('homeFavouriteAdvocates')), 400,
        scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await _shot(tester, '2_home_favourite_advocates');
  });

  testWidgets('favourite advocate list sorted', (tester) async {
    final deps = await _deps();
    await pumpApp(tester, deps, goTo: '/advocate/12345?date=2026-11-18');
    await _shot(tester, '3_favourite_advocate_sorted_by_item');
  });

  testWidgets('live all courts', (tester) async {
    final deps = await _deps();
    await pumpApp(tester, deps, goTo: '/live');
    await _shot(tester, '4_live_all_courts');
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('live favourites ($theme)', (tester) async {
      final deps = await _deps(theme: theme);
      await pumpApp(tester, deps, goTo: '/live');
      await tester.tap(find.text('Favourite advocates'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = Size(1080, 2340 * 1.2);
      await tester.pumpAndSettle();
      await _shot(tester, '5_live_favourite_advocates_$theme');
    });
  }

  testWidgets('live one advocate', (tester) async {
    final deps = await _deps();
    await pumpApp(tester, deps, goTo: '/live');
    await tester.tap(find.text('Favourite advocates'));
    await tester.pumpAndSettle();
    // The advocate with several items in Court 5: one row per court, as on the reference.
    final chip = find.byKey(const Key('liveFav-67890'), skipOffstage: false);
    await tester.dragUntilVisible(chip, find.byKey(const Key('liveOffice')), const Offset(-150, 0));
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await _shot(tester, '6_live_one_advocate');
  });

  testWidgets('notifications', (tester) async {
    final deps = await _deps();
    await pumpApp(tester, deps, goTo: '/notifications');
    await _shot(tester, '7_notifications_case_completed');
  });
}
