import '../../core/item_order.dart';
import '../../shared/models/models.dart';

/// One favourite-advocate matter against the live display board (one row of the live table).
class LiveFavRow {
  const LiveFavRow({
    required this.priority,
    required this.courtNo,
    required this.advocateInitials,
    required this.current,
    required this.item,
    required this.ahead,
    required this.reached,
    required this.etaMinutes,
    required this.listing,
  });

  /// 1-based position after sorting by item number across all courts.
  final int priority;
  final String courtNo;
  final String advocateInitials;

  /// What the board shows for the court ("D-130", "D-0" when the session has started), null when the
  /// court is not in session or not on the board.
  final String? current;

  /// The matter's item as the board writes items ("D-24.1").
  final String item;

  /// Items between the board's current item and this one; null when unknown or already passed.
  final int? ahead;

  /// The board shows this very item now.
  final bool reached;

  /// Estimated minutes until the item, from the court's observed pace; null when not known.
  final int? etaMinutes;
  final AdvocateListing listing;
}

/// Board item prefix for a Lexika list type ("Daily" -> D, "Supplementary" -> S).
String listPrefix(String listType) {
  final t = listType.trim();
  return t.isEmpty ? 'D' : t[0].toUpperCase();
}

/// "ARUN BHASKAR CHARAN S" -> "A B C S" (as on the reference display).
String advocateInitials(String name) {
  final words = name.trim().split(RegExp(r'[\s.]+')).where((w) => w.isNotEmpty);
  return words.map((w) => w[0].toUpperCase()).join(' ');
}

/// Removes repeated rows for the same matter (same court, list, item and case) and sorts the rest by
/// item number across all courts.
List<AdvocateListing> dedupeAndSort(Iterable<AdvocateListing> listings) {
  final seen = <String>{};
  final unique = [
    for (final c in listings)
      if (seen.add('${c.courtNo}|${listPrefix(c.listType)}|${c.itemNo.trim()}|${c.caseNumber ?? c.rawCase}')) c,
  ];
  return ItemOrder.sortByItem(unique,
      itemNo: (c) => c.itemNo, courtNo: (c) => c.courtNo, tieBreak: (c) => c.caseNumber ?? c.rawCase);
}

/// Every listing of an advocate's cause list, in one list.
List<AdvocateListing> allListings(AdvocateCauseList list) => [for (final g in list.courts) ...g.cases];

/// Builds the live rows for one advocate's listings against the board.
List<LiveFavRow> liveRows(List<AdvocateListing> listings, LiveBoard board, {required String advocateName}) {
  final courts = {for (final c in board.courts) c.courtNo: c};
  final initials = advocateInitials(advocateName);
  final rows = <LiveFavRow>[];
  for (final (i, l) in dedupeAndSort(listings).indexed) {
    final prefix = listPrefix(l.listType);
    final court = courts[l.courtNo];
    String? current;
    int? ahead;
    var reached = false;
    if (court != null && court.state == 'in_progress' && court.currentItem != null) {
      current = court.currentItem;
    } else if (court != null && court.state == 'session_started') {
      current = '$prefix-0';
    }
    final target = ItemOrder.parse(l.itemNo);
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
    final pace = court?.minutesPerItem;
    final eta = reached ? 0 : (ahead != null && pace != null ? ((ahead + 1) * pace).round() : null);
    rows.add(LiveFavRow(
      priority: i + 1,
      courtNo: l.courtNo,
      advocateInitials: initials,
      current: current,
      item: '$prefix-${l.itemNo.trim()}',
      ahead: ahead,
      reached: reached,
      etaMinutes: eta,
      listing: l,
    ));
  }
  return rows;
}

/// "7m", "1h 5m"; "<1m" for an item due within the minute.
String etaLabel(int minutes) {
  if (minutes < 1) return '<1m';
  if (minutes < 60) return '${minutes}m';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}
