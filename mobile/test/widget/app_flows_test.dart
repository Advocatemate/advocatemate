import 'package:advocatemate/features/authentication/google_auth_service.dart';
import 'package:advocatemate/features/authentication/session_controller.dart';
import 'package:advocatemate/features/dashboard/home_shell.dart';
import 'package:advocatemate/features/live_courts/live_courts_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_backend.dart';
import '../support/pump_app.dart';

void main() {
  Future<void> googleThenCode(WidgetTester tester, String code) async {
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('advocateCodeField')), code);
    await tester.tap(find.byKey(const Key('verifyAdvocateButton')));
    await tester.pumpAndSettle();
  }

  testWidgets('Scenario A: Google -> advocate code -> automatic verification -> dashboard', (tester) async {
    final deps = await makeDeps();
    final c = await pumpApp(tester, deps);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.byKey(const Key('advocateCodeField')), findsNothing); // code is never asked first

    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    expect(c.read(sessionProvider), isA<SessionNeedsAdvocateCode>());
    expect(find.text('Signed in with Google as adv.one@example.com'), findsOneWidget);
    expect(deps.tokens.tokens, isNull); // no session until the registry check passes

    // Scenario C: unknown code, exact message, and the user can correct it.
    await tester.enterText(find.byKey(const Key('advocateCodeField')), '99999');
    await tester.tap(find.byKey(const Key('verifyAdvocateButton')));
    await tester.pumpAndSettle();
    expect(find.text('Invalid Advocate Code. Please check your code and try again.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('advocateCodeField')), '12345');
    await tester.tap(find.byKey(const Key('verifyAdvocateButton')));
    await tester.pumpAndSettle();
    expect(c.read(sessionProvider), isA<SessionSignedIn>());
    expect(find.text('Welcome, ADVOCATE ONE'), findsOneWidget);
    expect(deps.tokens.tokens?.accessToken, 'acc-12345');
  });

  testWidgets('Continue without Advocate Code: signed in with Google only; the code can be added later',
      (tester) async {
    final deps = await makeDeps();
    final c = await pumpApp(tester, deps);
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    expect(find.text('Continue without Advocate Code'), findsOneWidget);
    await tester.tap(find.byKey(const Key('continueWithoutCodeButton')));
    await tester.pumpAndSettle();
    final s = c.read(sessionProvider);
    expect(s, isA<SessionSignedIn>());
    expect((s as SessionSignedIn).me.advocateCode, isNull);
    expect(find.text('Welcome, adv.one@example.com'), findsOneWidget);
    expect(deps.tokens.tokens?.accessToken, startsWith('acc-guest-'));

    // Next time, the code page is offered again and linking the code works as usual.
    routerOf(c).go('/more');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await googleThenCode(tester, '12345');
    expect(find.text('Welcome, ADVOCATE ONE'), findsOneWidget);
  });

  testWidgets('Scenario B: already linked Google account goes straight to the dashboard', (tester) async {
    final deps = await makeDeps();
    final c = await pumpApp(tester, deps);
    await googleThenCode(tester, '12345');
    routerOf(c).go('/more');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('advocateCodeField')), findsNothing);
    expect(find.text('Welcome, ADVOCATE ONE'), findsOneWidget);
  });

  for (final (name, email, code, message) in [
    ('D email mismatch', 'someone.else@example.com', '12345',
        'Your Google account email does not match the email registered for this advocate code. Please sign in with your registered email address.'),
    ('G not eligible', 'inactive.adv@example.com', '11111', 'This advocate code is not active for AdvocateMate access.'),
    ('no registered email', 'any@example.com', '22222',
        'This advocate code has no registered email address, so it cannot be verified.'),
  ]) {
    testWidgets('Scenario $name is denied with a clear message', (tester) async {
      final deps = await makeDeps();
      deps.google.email = email;
      final c = await pumpApp(tester, deps);
      await googleThenCode(tester, code);
      expect(find.text(message), findsOneWidget);
      expect(c.read(sessionProvider), isA<SessionNeedsAdvocateCode>());
      expect(deps.tokens.tokens, isNull);
    });
  }

  testWidgets('Scenarios E and F: one Google account <-> one advocate', (tester) async {
    final deps = await makeDeps();
    final c = await pumpApp(tester, deps);
    await googleThenCode(tester, '12345'); // google-sub-1 linked to 12345
    routerOf(c).go('/more');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch Google account'));
    await tester.pumpAndSettle();

    // E: a different Google account (same registered email) tries the already-linked code.
    deps.google.sub = 'google-sub-2';
    await googleThenCode(tester, '12345');
    expect(find.text('This advocate code is already linked to a different Google account.'), findsOneWidget);
    await tester.tap(find.text('Use a different Google account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);

    // F: a link token for the already-linked google-sub-1 is used against a second advocate.
    deps.google.sub = 'google-sub-1';
    deps.backend.on('POST', '/auth/google', (_) => {'status': 'advocate_code_required',
      'link_token': 'link:google-sub-1:adv.two@example.com', 'link_expires_in': 600, 'google_email': 'adv.two@example.com'});
    await googleThenCode(tester, '67890');
    expect(find.text('This Google account is already linked to a different advocate code.'), findsOneWidget);
  });

  testWidgets('cancelling the Google picker shows no error', (tester) async {
    final deps = await makeDeps();
    deps.google.failWith = GoogleSignInFailure.cancelled;
    await pumpApp(tester, deps);
    await tester.tap(find.byKey(const Key('googleSignInButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loginError')), findsNothing);
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets('switch Google account clears the session but not the permanent link', (tester) async {
    final deps = await makeDeps();
    final c = await pumpApp(tester, deps);
    await googleThenCode(tester, '12345');
    routerOf(c).go('/more');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch Google account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(deps.tokens.tokens, isNull);
    expect(deps.google.signOutCalls, greaterThan(0));
    deps.google
      ..sub = 'google-sub-2'
      ..email = 'adv.two@example.com';
    await googleThenCode(tester, '67890');
    expect(find.text('Welcome, ADVOCATE TWO'), findsOneWidget);
  });

  testWidgets('advocate deactivated in the registry is signed out with a message', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/auth/me', (_) => apiError(403, 'advocate_not_eligible', 'not active'));
    await pumpApp(tester, deps);
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Access ended: this advocate code is no longer active.'), findsOneWidget);
    expect(deps.tokens.tokens, isNull);
  });

  testWidgets('Cause List Monitoring shows the server figures and the courts not observed', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/cause-list/status', (_) => {
          'list_date': '2026-12-08', 'fetched_at': '2026-12-08T03:00:00Z', 'stale': false,
          'summary': {'UPLOADED': 27, 'ON LEAVE': 1}, 'courts': [],
          'monitoring': {
            'configured_courts': 35, 'observed': 28, 'uploaded': 27, 'pending': 0, 'not_sitting': 1, 'not_observed': 7,
            'pending_courts': [], 'not_sitting_courts': ['5'],
            'not_observed_courts': ['8', '14', '21', '25', '26', '27', '31'],
          },
        });
    await pumpApp(tester, deps);
    final card = find.byKey(const Key('causeListMonitoringCard'));
    await tester.scrollUntilVisible(find.byKey(const Key('mon-notObservedList')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: card, matching: find.text('Hearing date: 8 December 2026')), findsOneWidget);
    for (final (key, value) in [
      ('configured', '35'), ('observed', '28'), ('uploaded', '27'), ('pending', '0'), ('notObserved', '7'), ('notSitting', '1'),
    ]) {
      expect(find.descendant(of: find.byKey(Key('mon-$key')), matching: find.text(value)), findsOneWidget, reason: key);
    }
    // the user's own matters (ADVOCATE ONE: 3) count as tracked, as on the reference
    expect(find.descendant(of: find.byKey(const Key('mon-tracked')), matching: find.text('3')), findsOneWidget);
    expect(find.byKey(const Key('mon-pendingNone')), findsOneWidget);
    expect(find.text('Not observed (status unknown): Court 8, Court 14, Court 21, Court 25, Court 26, Court 27, Court 31'),
        findsOneWidget);
    expect(find.text('Not sitting / not applicable: Court 5'), findsOneWidget);
  });

  testWidgets('dashboard shows tracked matters, publication status and unread badge; no My List card or Quick Access',
      (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps);
    expect(find.text('Welcome, ADVOCATE ONE'), findsOneWidget);
    expect(find.text('You have 3 tracked matters today.'), findsOneWidget);
    // Cause List Monitoring (this fake server sends no monitoring figures: the app works them out)
    expect(find.text('Cause List Monitoring'), findsOneWidget);
    expect(find.text('Hearing date: 18 November 2026'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('mon-configured')), matching: find.text('35')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('mon-uploaded')), matching: find.text('1')), findsOneWidget);
    expect(find.text('1'), findsWidgets); // unread badge
    // The "My Cause List · Today" card and Quick Access are gone from Home.
    expect(find.textContaining('My Cause List'), findsNothing);
    expect(find.textContaining('Live Display'), findsNothing);
    expect(find.text('Court 3 · 2'), findsNothing);
  });

  testWidgets('advocate-wise daily list groups by court and filters by search', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/cause-list/daily?view=advocate&code=12345&date=2026-11-18');
    // the advocate's list: the innermost vertical scroller (the court pills scroll sideways)
    final list = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last;
    await tester.scrollUntilVisible(find.text('WP/11111/2026'), 200, scrollable: list);
    expect(find.text('WP/11111/2026'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('CMA/506/2012'), 200, scrollable: list);
    expect(find.text('CMA/506/2012'), findsOneWidget);
    expect(find.textContaining('IA/1/2026 – Condone Delay Petition'), findsOneWidget);
    // the list's own search box (the first field on this screen is the advocate code)
    final search = find.descendant(of: list, matching: find.byType(TextField));
    await tester.scrollUntilVisible(search, -200, scrollable: list);
    await tester.enterText(search, 'alpha');
    await tester.pumpAndSettle();
    expect(find.text('WP/11111/2026'), findsOneWidget);
    expect(find.text('CMA/506/2012'), findsNothing);
  });

  for (final (route, type, title) in [
    ('/cause-list/daily', 'D', 'Daily Cause List'),
    ('/cause-list/weekly', 'W', 'Weekly Cause List'),
    ('/cause-list/supplementary', 'S', 'Supplementary Cause List'),
  ]) {
    testWidgets('$title uses list type $type only', (tester) async {
      final deps = await makeDeps(signedIn: true);
      await pumpApp(tester, deps, goTo: route);
      expect(find.text(title), findsOneWidget);
      expect(find.text('COURT NO. 3'), findsOneWidget);
      final listCalls = deps.backend.paths().where((p) => p.contains('/cause-list/courts') || p.contains('/cause-list/dates'));
      expect(listCalls, isNotEmpty);
      expect(listCalls.every((p) => p.contains('list_type=$type')), isTrue);
    });
  }

  testWidgets('court-wise listing keeps source order and opens case details', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps, goTo: '/court/D/3?date=2026-11-18');
    expect(find.text('THE HONOURABLE SMT JUSTICE SAMPLE JUDGE'), findsOneWidget);
    final y1 = tester.getTopLeft(find.text('WP/11111/2026')).dy;
    final y2 = tester.getTopLeft(find.text('WP/333/2017')).dy;
    final y3 = tester.getTopLeft(find.text('WP/444/2018')).dy;
    expect(y1 < y2 && y2 < y3, isTrue);
    await tester.enterText(find.byType(TextField).first, 'delta');
    await tester.pumpAndSettle();
    expect(find.text('WP/11111/2026'), findsNothing);
    expect(find.text('WP/444/2018'), findsOneWidget);
    await tester.tap(find.text('WP/444/2018'));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cases/c5');
  });

  testWidgets('case details: pending enrichment does not block, then completes via polling', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps);
    routerOf(c).go('/cases/c1');
    // Spinner animates while pending, so pump fixed frames instead of settling.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('WP/11111/2026'), findsWidgets);
    expect(find.byKey(const Key('enrichment-pending')), findsOneWidget);
    expect(find.text('Not yet available'), findsOneWidget); // parties not invented while pending
    await tester.pump(const Duration(seconds: 2)); // first poll after 2 s backoff
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('enrichment-completed')), findsOneWidget);
    expect(find.text('The District Collector.,'), findsOneWidget);
    expect(find.text('ADVOCATE ONE'), findsOneWidget);
    expect(find.byKey(const Key('additionalCaseDetails')), findsOneWidget);
    expect(find.text('Complete Order History'), findsOneWidget);
  });

  testWidgets('live board current vs stale', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/live');
    expect(find.text('Live'), findsNWidgets(2)); // the board status chip and the bottom-bar tab
    expect(find.text('D-52'), findsOneWidget);
    expect(find.byKey(const Key('liveStaleBanner')), findsNothing);

    deps.backend.on('GET', '/live-courts', (_) => {
          'fetched_at': '2026-11-18T05:00:00Z', 'age_seconds': 4000, 'stale': true, 'is_current': false,
          'courts': [{'court_no': '1', 'state': 'in_progress', 'current_item': 'D-52', 'pending_serials': []}],
          'note': 'This display data is out of date. It is NOT the current court position.'});
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('liveStaleBanner')), findsOneWidget);
    expect(find.text('Not current'), findsOneWidget);
  });

  testWidgets('offline shows saved data with the required notice', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps, goTo: '/court/D/3?date=2026-11-18');
    expect(find.text('WP/11111/2026'), findsOneWidget);
    routerOf(c).go('/');
    await tester.pumpAndSettle();
    deps.backend.offline = true;
    routerOf(c).go('/court/D/3?date=2026-11-18');
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing saved information. This data may not be current.'), findsOneWidget);
    expect(find.text('WP/11111/2026'), findsOneWidget);
  });

  testWidgets('favourites: saved cases listed, advocate can be added', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await pumpApp(tester, deps, goTo: '/saved');
    expect(find.text('WP/11111/2026'), findsOneWidget);
    await tester.tap(find.text('Favourite Advocates'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing saved yet.'), findsOneWidget);
    await tester.tap(find.text('Add advocate'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '67890');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('ADVOCATE TWO'), findsOneWidget);
  });

  testWidgets('notification tap marks read and deep-links to the case', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps, goTo: '/notifications');
    expect(find.text('Case details updated'), findsOneWidget);
    await tester.tap(find.text('Case details updated'));
    await tester.pumpAndSettle();
    expect(deps.backend.paths().any((p) => p.startsWith('POST /api/v1/notifications/read')), isTrue);
    expect(routerOf(c).state.uri.path, '/cases/c1');
  });

  testWidgets('search returns results and navigates', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps, goTo: '/search');
    await tester.enterText(find.byKey(const Key('searchField')), 'gamma');
    await tester.tap(find.widgetWithText(FilledButton, 'Search Cases'));
    await tester.pumpAndSettle();
    expect(find.text('WP/333/2017'), findsOneWidget);
    await tester.tap(find.text('WP/333/2017'));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/cases/c4');
  });

  testWidgets('bottom navigation: Home, Search, Cause List, Live, More (no Saved)', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps);
    final nav = find.byType(AppBottomNav);
    final labels = [
      for (final t in tester.widgetList<Text>(find.descendant(of: nav, matching: find.byType(Text)))) t.data,
    ];
    expect(labels, ['Home', 'Search', 'Cause List', 'Live', 'More']);
    await tester.tap(find.descendant(of: nav, matching: find.text('Cause List')));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/my-list');
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/search');
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Log out'), findsOneWidget);
    await tester.ensureVisible(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(deps.tokens.tokens, isNull);
  });

  testWidgets('Live is a bottom-bar tab; the Home tile switches to it instead of stacking a copy', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps);
    await tester.tap(find.descendant(of: find.byType(AppBottomNav), matching: find.text('Live')));
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/live');
    expect(find.text('D-52'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing); // a tab, not a page pushed on top

    await tester.tap(find.descendant(of: find.byType(AppBottomNav), matching: find.text('More')));
    await tester.pumpAndSettle();
    final row = find.text('Live Court Display');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(routerOf(c).state.uri.path, '/live');
    expect(find.byType(LiveCourtsScreen), findsOneWidget); // one Live screen, in its tab
  });

  testWidgets('expired session returns to sign-in', (tester) async {
    final deps = await makeDeps(signedIn: true);
    deps.backend.on('GET', '/auth/me', (_) => apiError(401, 'session_revoked', 'revoked'));
    deps.backend.on('POST', '/auth/refresh', (_) => apiError(401, 'refresh_reused', 'reused'));
    await pumpApp(tester, deps);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('generated PDF is labelled as not official', (tester) async {
    final deps = await makeDeps(signedIn: true);
    final c = await pumpApp(tester, deps);
    routerOf(c).go('/pdf?kind=summary&case=c1');
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The label is shown before/independently of the download completing.
    expect(find.byKey(const Key('generatedNotice')), findsOneWidget);
    expect(find.textContaining('NOT an official court document'), findsOneWidget);
  });

  testWidgets('Telugu localisation renders', (tester) async {
    final deps = await makeDeps(signedIn: true);
    await deps.prefs.setLanguageCode('te');
    await pumpApp(tester, deps);
    expect(find.text('హోమ్'), findsOneWidget);
    expect(find.textContaining('స్వాగతం'), findsOneWidget);
  });
}
