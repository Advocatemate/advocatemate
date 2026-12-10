import '../../core/item_order.dart';
import '../../shared/models/models.dart';

/// Lists the display board calls (daily and supplementary). Weekly-list matters are not tracked live.
const trackedListPrefixes = {'D', 'S'};

/// Where the display board is relative to one item.
class BoardPosition {
  const BoardPosition({
    this.current,
    this.ahead,
    this.reached = false,
    this.etaMinutes,
    this.completed = false,
    this.passed = false,
  });

  /// What the board shows for the court ("D-130", "D-0" when the session has started); null when the
  /// court is not in session or not on the board.
  final String? current;

  /// Items between the board's current item and this one; null when unknown or already passed.
  final int? ahead;

  /// The board shows this very item now.
  final bool reached;

  /// Estimated minutes until the item, from the court's observed pace; null when not known.
  final int? etaMinutes;

  /// The board confirmed the item completed today (it moved on and did not keep the item back).
  final bool completed;

  /// The board has moved past the item on its list and does not list it as kept back or pending: the
  /// court is done with it.
  final bool passed;

  /// Done with: the board confirmed it completed, or has moved past it without keeping it back.
  bool get done => completed || passed;
}

final _itemNumber = RegExp(r'\d+(?:\.\d+)?');

/// Item numbers the board lists as kept back or pending for the court ("9", "10, 15").
Set<String> keptItems(BoardCourt court) => {
  for (final s in [court.keptBack ?? '', ...court.pendingSerials])
    for (final m in _itemNumber.allMatches(s)) m.group(0)!,
};

BoardPosition boardPosition(BoardCourt? court, String prefix, String itemNo) {
  if (court == null) return const BoardPosition();
  final completed = court.completedItems.contains('$prefix-${itemNo.trim()}');
  String? current;
  if (court.state == 'in_progress' && court.currentItem != null) {
    current = court.currentItem;
  } else if (court.state == 'session_started') {
    current = '$prefix-0';
  }
  int? ahead;
  var reached = false;
  var behind = false;
  final target = ItemOrder.parse(itemNo);
  final now = current == null ? null : ItemOrder.parse(current);
  final samePrefix = current != null && current.toUpperCase().startsWith('$prefix-');
  if (target != null && now != null && samePrefix) {
    if (target[0] == now[0] && target[1] == now[1]) {
      reached = true;
      ahead = 0;
    } else if (target[0] > now[0]) {
      ahead = target[0] - now[0] - 1;
    } else if (target[0] == now[0] && target[1] > now[1]) {
      ahead = 0; // a sub-item of the item being heard
    } else {
      behind = true;
    }
  }
  // "D-0" (session started, nothing called yet) is not past anything; kept-back numbers are on the list
  // the court is on now.
  final passed = behind && court.state == 'in_progress' && !keptItems(court).contains(itemNo.trim());
  final pace = court.minutesPerItem;
  final eta = reached ? 0 : (ahead != null && pace != null ? ((ahead + 1) * pace).round() : null);
  return BoardPosition(
    current: current,
    ahead: ahead,
    reached: reached,
    etaMinutes: eta,
    completed: completed,
    passed: passed,
  );
}

/// One row of the live table: a favourite-advocate matter or a custom alert against the display board.
class LiveFavRow {
  const LiveFavRow({
    required this.priority,
    required this.courtNo,
    required this.advocateInitials,
    required this.item,
    required this.position,
    this.listing,
    this.alert,
  });

  /// 1-based position after sorting by item number across all courts.
  final int priority;
  final String courtNo;

  /// Initials of every favourite advocate on the matter ("A B C S"), or the alert's label.
  final String advocateInitials;

  /// The item as the board writes items ("D-24.1").
  final String item;
  final BoardPosition position;
  final AdvocateListing? listing;
  final CustomAlert? alert;

  String? get current => position.current;
  int? get ahead => position.ahead;
  bool get reached => position.reached;
  int? get etaMinutes => position.etaMinutes;
}

/// Board item prefix for a Lexika list type ("Daily" -> D, "Supplementary" -> S, "Weekly" -> W).
String listPrefix(String listType) {
  final t = listType.trim();
  return t.isEmpty ? 'D' : t[0].toUpperCase();
}

/// "ARUN BHASKAR CHARAN S" -> "A B C S" (as on the reference display).
String advocateInitials(String name) {
  final words = name.trim().split(RegExp(r'[\s.]+')).where((w) => w.isNotEmpty);
  return words.map((w) => w[0].toUpperCase()).join(' ');
}

String _matterKey(AdvocateListing c) =>
    '${c.courtNo}|${listPrefix(c.listType)}|${c.itemNo.trim()}|${c.caseNumber ?? c.rawCase}';

/// Removes repeated rows for the same matter (same court, list, item and case) and sorts the rest by
/// item number across all courts.
List<AdvocateListing> dedupeAndSort(Iterable<AdvocateListing> listings) {
  final seen = <String>{};
  final unique = [for (final c in listings) if (seen.add(_matterKey(c))) c];
  return ItemOrder.sortByItem(unique,
      itemNo: (c) => c.itemNo, courtNo: (c) => c.courtNo, tieBreak: (c) => c.caseNumber ?? c.rawCase);
}

/// Every listing of an advocate's cause list, in one list.
List<AdvocateListing> allListings(AdvocateCauseList list) => [for (final g in list.courts) ...g.cases];

/// Listings on the lists the board calls (daily / supplementary): the "tracked" matters.
List<AdvocateListing> trackedListings(AdvocateCauseList list) =>
    [for (final c in allListings(list)) if (trackedListPrefixes.contains(listPrefix(c.listType))) c];

/// The "Office" table: every favourite advocate's tracked matters in one list, a matter shared by several
/// favourite advocates shown once (with all their initials), matters the court is done with left out
/// (confirmed completed, or passed and not kept back), sorted by item number across all courts.
List<LiveFavRow> officeRows(List<({String name, List<AdvocateListing> listings})> advocates, LiveBoard board) {
  final courts = {for (final c in board.courts) c.courtNo: c};
  final byKey = <String, ({AdvocateListing listing, List<String> names})>{};
  for (final a in advocates) {
    for (final l in a.listings) {
      if (!trackedListPrefixes.contains(listPrefix(l.listType))) continue;
      final e = byKey.putIfAbsent(_matterKey(l), () => (listing: l, names: <String>[]));
      if (!e.names.contains(a.name)) e.names.add(a.name);
    }
  }
  final entries = ItemOrder.sortByItem(byKey.values,
      itemNo: (e) => e.listing.itemNo,
      courtNo: (e) => e.listing.courtNo,
      tieBreak: (e) => e.listing.caseNumber ?? e.listing.rawCase);
  final rows = <LiveFavRow>[];
  for (final e in entries) {
    final l = e.listing;
    final prefix = listPrefix(l.listType);
    final pos = boardPosition(courts[l.courtNo], prefix, l.itemNo);
    if (pos.done) continue;
    rows.add(LiveFavRow(
      priority: rows.length + 1,
      courtNo: l.courtNo,
      advocateInitials: e.names.map(advocateInitials).join(' / '),
      item: '$prefix-${l.itemNo.trim()}',
      position: pos,
      listing: l,
    ));
  }
  return rows;
}

/// The live rows for one advocate's listings.
List<LiveFavRow> liveRows(List<AdvocateListing> listings, LiveBoard board, {required String advocateName}) =>
    officeRows([(name: advocateName, listings: listings)], board);

/// Custom alerts against the board, sorted by item number across courts (completed ones kept: the user
/// set them and removes them).
List<LiveFavRow> alertRows(List<CustomAlert> alerts, LiveBoard board) {
  final courts = {for (final c in board.courts) c.courtNo: c};
  final sorted = ItemOrder.sortByItem(alerts, itemNo: (a) => a.itemNo, courtNo: (a) => a.courtNo);
  return [
    for (final (i, a) in sorted.indexed)
      LiveFavRow(
        priority: i + 1,
        courtNo: a.courtNo,
        advocateInitials: a.label ?? '—',
        item: '${a.listPrefix}-${a.itemNo}',
        position: boardPosition(courts[a.courtNo], a.listPrefix, a.itemNo),
        alert: a,
      ),
  ];
}

/// One row of the live table: every item of one court, as on the reference display ("D-73, 156, 187").
/// A court's board shows one current item, so its items share the row's Curr.
class LiveCourtRow {
  const LiveCourtRow({required this.priority, required this.items});

  /// 1-based position, by the court's first item across all courts.
  final int priority;

  /// The court's items in item order (at least one).
  final List<LiveFavRow> items;

  String get courtNo => items.first.courtNo;
  String? get current => items.first.current;

  /// The item the row's Ahd and ETA are for: the first one the board has still to reach (or is at).
  LiveFavRow get next => items.firstWhere((r) => r.reached || r.ahead != null, orElse: () => items.first);

  /// Every advocate (or alert label) on the court's items, each once.
  String get advocates {
    final names = <String>[];
    for (final r in items) {
      for (final n in r.advocateInitials.split(' / ')) {
        if (n.trim().isNotEmpty && !names.contains(n)) names.add(n);
      }
    }
    if (names.length > 1) names.remove('—');
    return names.isEmpty ? '—' : names.join(' / ');
  }

  /// The item numbers as the row writes them: the list prefix only where it changes ("D-73", "156", "S-4").
  List<String> get itemLabels => [
    for (final (i, r) in items.indexed)
      i > 0 && _prefixOf(items[i - 1].item) == _prefixOf(r.item) ? r.item.substring(r.item.indexOf('-') + 1) : r.item,
  ];
}

String _prefixOf(String item) => item.contains('-') ? item.substring(0, item.indexOf('-')) : '';

/// Puts each court's items in one row. [rows] are sorted by item number across courts, so each court sits
/// where its first item comes, and its items stay in item order.
List<LiveCourtRow> groupByCourt(List<LiveFavRow> rows) {
  final byCourt = <String, List<LiveFavRow>>{};
  for (final r in rows) {
    byCourt.putIfAbsent(r.courtNo, () => []).add(r);
  }
  return [for (final (i, items) in byCourt.values.indexed) LiveCourtRow(priority: i + 1, items: items)];
}

/// "7m", "1h 5m"; "<1m" for an item due within the minute.
String etaLabel(int minutes) {
  if (minutes < 1) return '<1m';
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}
