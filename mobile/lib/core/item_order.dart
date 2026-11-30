/// Cause-list item numbers ("4", "24.1", "D-130", " 32 ") compared as numbers, never as text,
/// so 2 comes before 10 and 24 before 24.1 before 24.2 before 25.
///
/// Missing or unreadable item numbers sort after all readable ones (in text order among themselves),
/// so nothing is dropped and the order is always the same for the same data.
class ItemOrder {
  const ItemOrder._();

  static final _number = RegExp(r'^(?:[A-Za-z]{1,3}\s*-\s*)?(\d{1,6})(?:\.(\d{1,4}))?$');

  /// "24.1" -> [24, 1]; "D-130" -> [130, 0]; anything else -> null.
  static List<int>? parse(Object? itemNo) {
    if (itemNo == null) return null;
    if (itemNo is int) return [itemNo, 0];
    final m = _number.firstMatch(itemNo.toString().trim());
    if (m == null) return null;
    return [int.parse(m.group(1)!), int.parse(m.group(2) ?? '0')];
  }

  /// Ascending by item number.
  static int compare(Object? a, Object? b) {
    final pa = parse(a), pb = parse(b);
    if (pa == null || pb == null) {
      if (pa != null) return -1;
      if (pb != null) return 1;
      return (a?.toString() ?? '').compareTo(b?.toString() ?? '');
    }
    final c = pa[0].compareTo(pb[0]);
    return c != 0 ? c : pa[1].compareTo(pb[1]);
  }

  /// Court numbers: numeric when possible ("2" before "10").
  static int compareCourt(String? a, String? b) {
    final na = int.tryParse(a ?? ''), nb = int.tryParse(b ?? '');
    if (na != null && nb != null) return na.compareTo(nb);
    if (na != null) return -1;
    if (nb != null) return 1;
    return (a ?? '').compareTo(b ?? '');
  }

  /// Sorts [items] by item number across all courts (never grouped by court first). Ties are broken by
  /// court number, then [tieBreak] (for example the case number), so equal item numbers always come out
  /// in the same order. Returns a new list; [items] is not changed.
  static List<T> sortByItem<T>(
    Iterable<T> items, {
    required Object? Function(T) itemNo,
    String? Function(T)? courtNo,
    String? Function(T)? tieBreak,
  }) {
    final indexed = items.indexed.toList();
    indexed.sort((x, y) {
      var c = compare(itemNo(x.$2), itemNo(y.$2));
      if (c == 0 && courtNo != null) c = compareCourt(courtNo(x.$2), courtNo(y.$2));
      if (c == 0 && tieBreak != null) c = (tieBreak(x.$2) ?? '').compareTo(tieBreak(y.$2) ?? '');
      return c != 0 ? c : x.$1.compareTo(y.$1); // stable
    });
    return [for (final e in indexed) e.$2];
  }
}
