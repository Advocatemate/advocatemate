import '../../core/item_order.dart';
import '../../shared/models/models.dart';

/// Lists the display board calls (daily and supplementary). Weekly-list matters are not tracked live.
const trackedListPrefixes = {'D', 'S'};

/// Where the display board is relative to one item.
class BoardPosition {
  const BoardPosition({this.current, this.ahead, this.reached = false, this.etaMinutes, this.completed = false});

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
}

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
    }
  }
  final pace = court.minutesPerItem;
  final eta = reached ? 0 : (ahead != null && pace != null ? ((ahead + 1) * pace).round() : null);
  return BoardPosition(current: current, ahead: ahead, reached: reached, etaMinutes: eta, completed: completed);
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
/// favourite advocates shown once (with all their initials), matters the board confirmed completed left
/// out, sorted by item number across all courts.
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
    if (pos.completed) continue;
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

/// "7m", "1h 5m"; "<1m" for an item due within the minute.
String etaLabel(int minutes) {
  if (minutes < 1) return '<1m';
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}
