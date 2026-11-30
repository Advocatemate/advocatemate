import 'package:advocatemate/core/item_order.dart';
import 'package:advocatemate/features/live_courts/favourite_live.dart';
import 'package:advocatemate/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

AdvocateListing _l(String court, String item, {String type = 'Daily', String? caseNo, String? caseId}) => AdvocateListing(
  itemNo: item,
  courtNo: court,
  listType: type,
  rawCase: caseNo ?? 'WP/$item/2026',
  caseNumber: caseNo ?? 'WP/$item/2026',
  caseId: caseId,
);

LiveBoard _board(List<BoardCourt> courts) =>
    LiveBoard(fetchedAt: '2026-11-30T09:00:00Z', ageSeconds: 5, stale: false, isCurrent: true, courts: courts);

void main() {
  group('ItemOrder', () {
    test('sorts numerically across all courts, not alphabetically and not by court', () {
      // The example from the requirement.
      final cases = [_l('1', '32'), _l('2', '34'), _l('3', '4'), _l('4', '6'), _l('4', '30')];
      final sorted = ItemOrder.sortByItem(cases, itemNo: (c) => c.itemNo, courtNo: (c) => c.courtNo);
      expect([for (final c in sorted) 'Court ${c.courtNo} · ${c.itemNo}'],
          ['Court 3 · 4', 'Court 4 · 6', 'Court 4 · 30', 'Court 1 · 32', 'Court 2 · 34']);
    });

    test('10 after 2, sub-items in order, prefixes and spaces tolerated', () {
      final items = ['10', '2', '24.10', '24.2', '24', '25', ' 3 ', 'D-1'];
      final sorted = ItemOrder.sortByItem(items, itemNo: (i) => i);
      expect(sorted, ['D-1', '2', ' 3 ', '10', '24', '24.2', '24.10', '25']);
    });

    test('missing or invalid item numbers go last, in a fixed order, and are kept', () {
      final sorted = ItemOrder.sortByItem<String?>(['abc', null, '7', '', '1'], itemNo: (i) => i);
      expect(sorted, ['1', '7', null, '', 'abc']);
      expect(ItemOrder.compare(5, '5'), 0); // numbers and strings compare alike
    });

    test('equal item numbers: court, then the tie-break, consistently', () {
      final cases = [_l('10', '5', caseNo: 'WP/9/2020'), _l('2', '5', caseNo: 'WP/2/2020'), _l('2', '5', caseNo: 'WP/1/2020')];
      final sorted = ItemOrder.sortByItem(cases,
          itemNo: (c) => c.itemNo, courtNo: (c) => c.courtNo, tieBreak: (c) => c.caseNumber);
      expect([for (final c in sorted) '${c.courtNo}:${c.caseNumber}'], ['2:WP/1/2020', '2:WP/2/2020', '10:WP/9/2020']);
    });
  });

  group('live rows', () {
    test('items ahead, reached, passed, other list, and ETA from the court pace', () {
      final board = _board([
        const BoardCourt(courtNo: '1', state: 'in_progress', currentItem: 'D-36', minutesPerItem: 0.5),
        const BoardCourt(courtNo: '4', state: 'in_progress', currentItem: 'D-130'),
        const BoardCourt(courtNo: '5', state: 'in_progress', currentItem: 'D-41'),
        const BoardCourt(courtNo: '6', state: 'in_progress', currentItem: 'S-3'),
        const BoardCourt(courtNo: '7', state: 'not_in_session'),
        const BoardCourt(courtNo: '8', state: 'session_started'),
      ]);
      final rows = liveRows([
        _l('5', '76'),
        _l('1', '43'),
        _l('4', '24'),
        _l('1', '36'),
        _l('6', '9'),
        _l('7', '2'),
        _l('8', '3'),
        _l('4', '24'), // repeated matter: shown once
      ], board, advocateName: 'ARUN BHASKAR CHARAN S');

      expect([for (final r in rows) r.item], ['D-2', 'D-3', 'D-9', 'D-24', 'D-36', 'D-43', 'D-76']);
      expect([for (final r in rows) r.priority], [1, 2, 3, 4, 5, 6, 7]);
      final by = {for (final r in rows) '${r.courtNo}/${r.item}': r};
      expect(by['1/D-43']!.ahead, 6); // 37..42
      expect(by['1/D-43']!.etaMinutes, 4); // 7 items x 0.5 min
      expect(by['1/D-36']!.reached, isTrue);
      expect(by['5/D-76']!.ahead, 34);
      expect(by['5/D-76']!.etaMinutes, isNull); // no observed pace yet
      expect(by['4/D-24']!.ahead, isNull); // the court is past it
      expect(by['6/D-9']!.ahead, isNull); // the board is on the supplementary list
      expect(by['7/D-2']!.current, isNull);
      expect(by['8/D-3']!.current, 'D-0');
      expect(by['8/D-3']!.ahead, 2);
      expect(rows.first.advocateInitials, 'A B C S');
    });

    test('ETA labels', () {
      expect(etaLabel(0), '<1m');
      expect(etaLabel(7), '7m');
      expect(etaLabel(60), '1h');
      expect(etaLabel(65), '1h 5m');
    });
  });
}
