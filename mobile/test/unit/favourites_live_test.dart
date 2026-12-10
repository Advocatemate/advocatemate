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

      // Court 4 is past item 24 and did not keep it back: done, so not listed.
      expect([for (final r in rows) r.item], ['D-2', 'D-3', 'D-9', 'D-36', 'D-43', 'D-76']);
      expect([for (final r in rows) r.priority], [1, 2, 3, 4, 5, 6]);
      final by = {for (final r in rows) '${r.courtNo}/${r.item}': r};
      expect(by['1/D-43']!.ahead, 6); // 37..42
      expect(by['1/D-43']!.etaMinutes, 4); // 7 items x 0.5 min
      expect(by['1/D-36']!.reached, isTrue);
      expect(by['5/D-76']!.ahead, 34);
      expect(by['5/D-76']!.etaMinutes, isNull); // no observed pace yet
      expect(by['4/D-24'], isNull); // the court is past it
      expect(by['6/D-9']!.ahead, isNull); // the board is on the supplementary list
      expect(by['7/D-2']!.current, isNull);
      expect(by['8/D-3']!.current, 'D-0');
      expect(by['8/D-3']!.ahead, 2);
      expect(rows.first.advocateInitials, 'A B C S');
    });

    test("one row per court: its items together, prefix only where it changes, timed for the court's next item", () {
      // As on the reference display: Court 6 at D-28 with items 73, 156, 187 and 187.1 is one row.
      final board = _board([
        const BoardCourt(courtNo: '6', state: 'in_progress', currentItem: 'D-28', minutesPerItem: 1),
        const BoardCourt(courtNo: '22', state: 'in_progress', currentItem: 'D-17'),
        const BoardCourt(courtNo: '4', state: 'in_progress', currentItem: 'D-92'),
      ]);
      final rows = officeRows([
        (name: 'VICTOR CHARLIE SIERRA SIERRA', listings: [_l('6', '187'), _l('6', '73'), _l('22', '25'), _l('4', '91.1')]),
        (name: 'CHARLIE SIERRA', listings: [_l('6', '156'), _l('6', '187.1'), _l('4', '91'), _l('4', '95'), _l('22', '1', type: 'Supplementary')]),
      ], board);
      final groups = groupByCourt(rows);

      expect([for (final g in groups) g.courtNo], ['22', '6', '4']); // by each court's first item: 1, 73, 91
      expect([for (final g in groups) g.priority], [1, 2, 3]);
      expect(groups[0].itemLabels, ['S-1', 'D-25']); // the prefix changes, so both show it
      expect(groups[1].itemLabels, ['D-73', '156', '187', '187.1']);
      expect(groups[2].itemLabels, ['D-95']); // Court 4 is past 91 and 91.1: done, so left out
      expect(groups[1].current, 'D-28');
      expect(groups[1].next.item, 'D-73');
      expect(groups[1].next.ahead, 44);
      expect(groups[1].advocates, 'V C S S / C S');
      expect(groups[2].next.item, 'D-95');
      expect(groups[2].next.ahead, 2);
      // Every item stays in the row, each with its own matter.
      expect([for (final r in groups[1].items) r.listing!.caseNumber],
          ['WP/73/2026', 'WP/156/2026', 'WP/187/2026', 'WP/187.1/2026']);
    });

    test('passed items are done unless the board keeps them back; a sub-item before the current one is passed', () {
      const court = BoardCourt(courtNo: '11', state: 'in_progress', currentItem: 'D-49', keptBack: '9', pendingSerials: ['9', '10', '24.1']);
      expect(boardPosition(court, 'D', '9').done, isFalse); // kept back
      expect(boardPosition(court, 'D', '10').done, isFalse); // pending
      expect(boardPosition(court, 'D', '24.1').done, isFalse); // pending sub-item
      expect(boardPosition(court, 'D', '12').passed, isTrue);
      expect(boardPosition(court, 'D', '12').done, isTrue);
      expect(boardPosition(court, 'D', '49').done, isFalse); // being heard
      expect(boardPosition(court, 'D', '50').done, isFalse);
      expect(boardPosition(court, 'S', '3').done, isFalse); // another list: the board says nothing about it
      const sub = BoardCourt(courtNo: '2', state: 'in_progress', currentItem: 'D-30.2');
      expect(boardPosition(sub, 'D', '30.1').passed, isTrue);
      expect(boardPosition(sub, 'D', '30.3').done, isFalse);
      // Session started (shown as D-0) or not sitting: nothing is passed.
      expect(boardPosition(const BoardCourt(courtNo: '3', state: 'session_started'), 'D', '1').done, isFalse);
      expect(boardPosition(const BoardCourt(courtNo: '3', state: 'not_in_session'), 'D', '1').done, isFalse);
    });

    test('alert rows of one court share a row; labels listed once, blank labels dropped', () {
      final board = _board([const BoardCourt(courtNo: '1', state: 'in_progress', currentItem: 'D-50')]);
      final alerts = [
        const CustomAlert(id: 'a', listDate: '2026-11-30', courtNo: '1', itemNo: '60', label: 'Bail', createdAt: ''),
        const CustomAlert(id: 'b', listDate: '2026-11-30', courtNo: '1', itemNo: '55', createdAt: ''),
        const CustomAlert(id: 'c', listDate: '2026-11-30', courtNo: '1', itemNo: '70', label: 'Bail', createdAt: ''),
      ];
      final g = groupByCourt(alertRows(alerts, board)).single;
      expect(g.itemLabels, ['D-55', '60', '70']);
      expect(g.advocates, 'Bail');
      expect(g.next.ahead, 4);
    });

    test('ETA labels', () {
      expect(etaLabel(0), '<1m');
      expect(etaLabel(7), '7m');
      expect(etaLabel(60), '1h');
      expect(etaLabel(65), '1h 5m');
    });
  });
}
