import 'package:flutter_test/flutter_test.dart';

import 'package:advocatemate/features/favourites/advocate_matters.dart';
import 'package:advocatemate/features/live_courts/current_item_sheet.dart';
import 'package:advocatemate/features/live_courts/favourite_live.dart';
import 'package:advocatemate/shared/hearing_date.dart';
import 'package:advocatemate/shared/models/models.dart';

AdvocateListing _l(String court, String item, {String type = 'Daily', String? number}) => AdvocateListing(
  itemNo: item,
  courtNo: court,
  listType: type,
  rawCase: number ?? 'WP/$court$item/2026',
  caseNumber: number ?? 'WP/$court$item/2026',
);

AdvocateCauseList _list(String code, List<AdvocateCourtGroup> courts, {bool offered = true}) => AdvocateCauseList(
  advocateCode: code,
  listDate: '2026-12-14',
  totalCases: courts.fold(0, (n, g) => n + g.cases.length),
  courts: courts,
  dateOfferedBySource: offered,
);

CustomAlert _alert(String court, String item, {String prefix = 'D'}) =>
    CustomAlert(id: 'a$court$item', listDate: '2026-12-14', courtNo: court, listPrefix: prefix, itemNo: item, createdAt: '');

void main() {
  // One advocate as on the reference: daily matters in courts 4, 6, 12, 24 and one weekly in 15.
  final sample = _list('20915', [
    AdvocateCourtGroup(courtNo: '4', cases: [_l('4', '42')], judges: const ['JUSTICE A', 'JUSTICE B']),
    AdvocateCourtGroup(courtNo: '6', cases: [_l('6', '35'), _l('6', '30')], judges: const ['JUSTICE C']),
    AdvocateCourtGroup(courtNo: '12', cases: [_l('12', '73')]),
    AdvocateCourtGroup(courtNo: '15', cases: [_l('15', '9', type: 'Weekly')]),
    AdvocateCourtGroup(courtNo: '24', cases: [_l('24', '76'), _l('24', '76')]), // listed twice by the source
  ]);

  test('counts by publication, each matter once; weekly included', () {
    final m = AdvocateMatters.of(sample);
    expect(m.count(MatterCategory.daily), 5);
    expect(m.count(MatterCategory.weekly), 1);
    expect(m.count(MatterCategory.supplementary), 0);
    expect(m.total, 6);
    expect(m.publications, 2);
    expect(m.firstCategory, MatterCategory.daily);
  });

  test('courts of a publication by earliest item, matters in item order, with their judges', () {
    final courts = AdvocateMatters.of(sample).courts(MatterCategory.daily);
    expect([for (final c in courts) '${c.courtNo}:${c.earliestItem}'], ['6:30', '4:42', '12:73', '24:76']);
    expect([for (final c in courts.first.cases) c.itemNo], ['30', '35']);
    expect(courts.first.judges, ['JUSTICE C']);
    expect(courts[1].judges, ['JUSTICE A', 'JUSTICE B']);
    expect(courts[2].judges, isEmpty);
  });

  test('Home court order: by earliest item across all lists (reference, 12 Dec: 15, 6, 4, 12, 24)', () {
    expect(AdvocateMatters.of(sample).courtOrder, ['15', '6', '4', '12', '24']);
  });

  test("a court whose earliest matter is a sub-item heard with another's item ranks by its own main matter", () {
    // As seen on the reference for one advocate: Court 13 item 15, Court 15 item 36, Court 22 items 1.1, 38, 38.1.
    // Reference: Court 13, Court 15, Court 22 ("Earliest item 1"); First: Court 13 · Item 15.
    final l = _list('1', [
      AdvocateCourtGroup(courtNo: '22', cases: [_l('22', '1.1'), _l('22', '38'), _l('22', '38.1')]),
      AdvocateCourtGroup(courtNo: '13', cases: [_l('13', '15')]),
      AdvocateCourtGroup(courtNo: '15', cases: [_l('15', '36')]),
    ]);
    final m = AdvocateMatters.of(l);
    final courts = m.courts(MatterCategory.daily);
    expect([for (final c in courts) c.courtNo], ['13', '15', '22']);
    expect([for (final c in courts) c.earliestItem], ['15', '36', '1']);
    expect(m.courtOrder, ['13', '15', '22']);
  });

  test('sub-items order after their main item, and court numbers are never built from items', () {
    final l = _list('1', [
      AdvocateCourtGroup(courtNo: '2', cases: [_l('2', '10.1'), _l('2', '10'), _l('2', '9')]),
    ]);
    final c = AdvocateMatters.of(l).courts(MatterCategory.daily).single;
    expect(c.courtNo, '2');
    expect([for (final x in c.cases) x.itemNo], ['9', '10', '10.1']);
  });

  test('passed-over matters are the daily matters the board still holds back', () {
    const passed = PassedOverList(listDate: '2026-12-14', courts: [
      PassedOverCourt(courtNo: '6', items: [
        PassedOverEntry(itemNo: '30', listPrefix: 'D', status: 'pending', firstSeenAt: '', lastSeenAt: ''),
        PassedOverEntry(itemNo: '35', listPrefix: 'D', status: 'no_longer_pending', firstSeenAt: '', lastSeenAt: ''),
      ]),
    ]);
    final m = AdvocateMatters.of(sample, passedOver: pendingPassedOver(passed));
    expect([for (final c in m.of(MatterCategory.passedOver)) '${c.courtNo}-${c.itemNo}'], ['6-30']);
    expect(m.total, 6); // a passed-over matter is not counted twice
  });

  test('a date the source has not published yet has no matters', () {
    final m = AdvocateMatters.of(_list('1', [AdvocateCourtGroup(courtNo: '1', cases: [_l('1', '1')])], offered: false));
    expect(m.total, 0);
    expect(m.firstCategory, isNull);
  });

  test('tracked matters: own and favourite advocates once each, shared matters once, alerts on other items', () {
    final own = _list('11111', [AdvocateCourtGroup(courtNo: '3', cases: [_l('3', '10', number: 'WP/1/2026')])]);
    // a favourite advocate on the same matter, plus one more
    final fav = _list('22222', [
      AdvocateCourtGroup(courtNo: '3', cases: [_l('3', '10', number: 'WP/1/2026'), _l('3', '12', number: 'WP/2/2026')]),
      AdvocateCourtGroup(courtNo: '15', cases: [_l('15', '4', type: 'Weekly', number: 'CRP/1/2026')]),
    ]);
    final alerts = [_alert('3', '12'), _alert('5', '36')]; // the first is an item already tracked
    expect(trackedMatterCount([own, fav, null], alerts), 4); // WP/1, WP/2, CRP/1 (weekly), alert 5/36
    expect(trackedMatterCount(const [], const []), 0);
  });

  test('two cases at one item are two matters', () {
    final l = _list('1', [
      AdvocateCourtGroup(courtNo: '3', cases: [_l('3', '10', number: 'WP/1/2026'), _l('3', '10', number: 'WP/9/2026')]),
    ]);
    expect(trackedMatterCount([l], const []), 2);
  });

  test('bench kind from the number of judges', () {
    expect(benchKind(const ['A'], single: 'S', division: 'D'), 'S');
    expect(benchKind(const ['A', 'B'], single: 'S', division: 'D'), 'D');
    expect(benchKind(const [], single: 'S', division: 'D'), isNull);
  });

  group('hearing date', () {
    final sat = DateTime(2026, 12, 12, 15);
    test('a later published date is the hearing date when no court sits today', () {
      expect(resolveHearingDate(now: sat, published: '2026-12-14', sittingToday: false), '2026-12-14');
    });
    test('today stays the hearing date while courts sit, even when tomorrow is published', () {
      expect(resolveHearingDate(now: sat, published: '2026-12-14', sittingToday: true), '2026-12-12');
    });
    test('after 16:15 IST the date moves to the next published lists, whatever the board still shows', () {
      DateTime ist(int h, int m) => DateTime.utc(2026, 12, 22, h, m).subtract(const Duration(hours: 5, minutes: 30));
      expect(courtDayOver(ist(16, 14)), isFalse);
      expect(courtDayOver(ist(16, 15)), isTrue);
      String? at(DateTime now, String published) =>
          resolveHearingDate(now: now.toLocal(), published: published, sittingToday: true);
      expect(at(ist(16, 14), '2026-12-23'), '2026-12-22');
      expect(at(ist(16, 15), '2026-12-23'), '2026-12-23');
      expect(at(ist(17, 0), '2026-12-22'), '2026-12-22'); // the next lists are not out yet: never assumed
    });
    test('waits for the board before moving to a later date', () {
      expect(resolveHearingDate(now: sat, published: '2026-12-14'), isNull);
    });
    test('an older published date or no status means today', () {
      expect(resolveHearingDate(now: sat, published: '2026-12-11', sittingToday: false), '2026-12-12');
      expect(resolveHearingDate(now: sat, statusFailed: true), '2026-12-12');
      expect(resolveHearingDate(now: sat), isNull);
    });
    test("today's publication: accepted when courts sit or today's lists are published", () {
      expect(todayHasPublication(now: sat, published: '2026-12-14', sittingToday: false), isFalse); // waiting banner
      expect(todayHasPublication(now: sat, published: '2026-12-12', sittingToday: false), isTrue);
      expect(todayHasPublication(now: sat, published: '2026-12-14', sittingToday: true), isTrue);
      expect(todayHasPublication(now: sat, published: '2026-12-14'), isNull); // board still loading
    });
  });

  group('running items for Curr', () {
    const listing = CourtListing(listType: 'D', listDate: '2026-12-14', courtNo: '3', status: 'synced', totalCases: 4, items: [
      ListingItem(sequence: 1, itemNo: '77', caseNumber: 'WP/77/2026'),
      ListingItem(sequence: 3, itemNo: '78.1', caseNumber: 'WP/781/2026'),
      ListingItem(sequence: 2, itemNo: '78', caseNumber: 'WP/78/2026'),
      ListingItem(sequence: 4, itemNo: '79', caseNumber: 'WP/79/2026'),
    ]);
    test('the main item and its sub-items, in item order', () {
      expect([for (final i in runningItems(listing, 'D-78')) i.itemNo], ['78', '78.1']);
      expect([for (final i in runningItems(listing, 'D-78.1')) i.itemNo], ['78', '78.1']);
      expect(runningItems(listing, 'D-90'), isEmpty);
      expect(runningItems(listing, 'garbled'), isEmpty);
    });
    test('the board item says which list to read', () {
      expect(boardListType('S-4'), 'S');
      expect(boardListType('D-78'), 'D');
      expect(boardListType('78'), 'D');
    });
  });

  test('a custom alert row shows its label and the listed case', () {
    final a = _alert('5', '36').copyWith(
      label: 'Bail',
      cases: const [CustomAlertCase(itemNo: '36', caseNumber: 'WP/12345/2026')],
    );
    expect(alertRowLabel(a), 'Bail · WP/12345/2026');
    expect(alertRowLabel(_alert('5', '36')), '—');
    expect(alertRowLabel(_alert('5', '36').copyWith(label: 'Bail')), 'Bail');
  });
}
