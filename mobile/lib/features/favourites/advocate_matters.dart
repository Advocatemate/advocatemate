import '../../core/item_order.dart';
import '../../shared/models/models.dart';
import '../live_courts/favourite_live.dart';

/// The publications an advocate's matters are listed in, in the order they are shown and ranked.
enum MatterCategory { daily, supplementary, weekly, passedOver }

/// The category of a Lexika list type ("Daily" / "Supplementary" / "Weekly").
MatterCategory categoryOf(String listType) => switch (listPrefix(listType)) {
  'S' => MatterCategory.supplementary,
  'W' => MatterCategory.weekly,
  _ => MatterCategory.daily,
};

int _rank(String listType) => categoryOf(listType).index;

/// "D-78.1" style key of a passed-over entry, matched against listings by court, list and item.
String _slot(String court, String prefix, String item) => '${court.trim()}|${prefix.toUpperCase()}|${item.trim()}';

/// The items the display board passed over and has not called back yet, as court|prefix|item keys.
Set<String> pendingPassedOver(PassedOverList? list) => {
  if (list != null)
    for (final c in list.courts)
      for (final e in c.items)
        if (e.status == 'pending') _slot(c.courtNo, e.listPrefix, e.itemNo),
};

/// The matters listed in one court for one advocate, with the bench sitting there.
class CourtMatters {
  const CourtMatters({
    required this.courtNo,
    required this.cases,
    this.bench,
    this.judges = const [],
    this.sittingNotes = const [],
    this.sittingTime,
    this.proceedingMode,
  });
  final String courtNo;

  /// In item order (earliest first); never empty.
  final List<AdvocateListing> cases;
  final String? bench;
  final List<String> judges;
  final List<String> sittingNotes;
  final String? sittingTime;
  final String? proceedingMode;

  /// The court's earliest item as the reference shows it: its main number ("1" for a 1.1 heard with
  /// item 1), which is also when to be in court.
  String get earliestItem => mainItemNo(cases.first.itemNo);

  /// What courts are ordered by (as on the reference): the earliest matter of the advocate's own that is
  /// not a sub-item heard along with another matter; the earliest sub-item when the court has only those.
  AdvocateListing get orderMatter => cases.firstWhere((c) => !isSubItem(c.itemNo), orElse: () => cases.first);
}

/// Everything an advocate has on one hearing date, by publication.
class AdvocateMatters {
  AdvocateMatters._(this._byCategory, this._courts);

  /// Builds the summary from the advocate's cause list and the day's passed-over list. A matter listed
  /// twice (same court, list, item and case) counts once.
  factory AdvocateMatters.of(AdvocateCauseList? list, {Set<String> passedOver = const {}}) {
    final unique = list == null || !list.dateOfferedBySource ? const <AdvocateListing>[] : dedupeAndSort(allListings(list));
    final by = {for (final c in MatterCategory.values) c: <AdvocateListing>[]};
    for (final c in unique) {
      by[categoryOf(c.listType)]!.add(c);
      if (passedOver.contains(_slot(c.courtNo, listPrefix(c.listType), c.itemNo))) by[MatterCategory.passedOver]!.add(c);
    }
    return AdvocateMatters._(by, {for (final g in list?.courts ?? const <AdvocateCourtGroup>[]) g.courtNo: g});
  }

  final Map<MatterCategory, List<AdvocateListing>> _byCategory;
  final Map<String, AdvocateCourtGroup> _courts;

  List<AdvocateListing> of(MatterCategory c) => _byCategory[c]!;
  int count(MatterCategory c) => of(c).length;

  /// Every matter once (passed-over matters are daily or supplementary matters already).
  List<AdvocateListing> get all => [
    for (final c in [MatterCategory.daily, MatterCategory.supplementary, MatterCategory.weekly]) ...of(c),
  ];
  int get total => all.length;

  /// Daily, supplementary and weekly lists that have at least one matter.
  int get publications =>
      [MatterCategory.daily, MatterCategory.supplementary, MatterCategory.weekly].where((c) => count(c) > 0).length;

  /// The first category with matters (daily before supplementary before weekly before passed over).
  MatterCategory? get firstCategory {
    for (final c in MatterCategory.values) {
      if (count(c) > 0) return c;
    }
    return null;
  }

  /// One category's matters court by court, courts ordered by their earliest item (then court number).
  List<CourtMatters> courts(MatterCategory category) => courtsOf(of(category), _courts);

  /// Courts across all lists for Home's court pills, as on the reference: by each court's earliest main
  /// matter whatever its list (a weekly item 4 comes before a daily item 30).
  List<String> get courtOrder => [for (final c in courtsOf(all, _courts)) c.courtNo];
}

/// "24.1" (heard along with item 24) is a sub-item; "24" and "D-24" are not.
bool isSubItem(String itemNo) => (ItemOrder.parse(itemNo)?[1] ?? 0) != 0;

/// "24.1" -> "24"; "D-130" -> "130"; unreadable item numbers are returned as they are.
String mainItemNo(String itemNo) => ItemOrder.parse(itemNo)?.first.toString() ?? itemNo.trim();

/// Groups listings by court, each court's matters in item order, courts by their earliest main matter
/// ([CourtMatters.orderMatter]).
List<CourtMatters> courtsOf(List<AdvocateListing> listings, Map<String, AdvocateCourtGroup> groups) {
  final byCourt = <String, List<AdvocateListing>>{};
  for (final c in listings) {
    byCourt.putIfAbsent(c.courtNo, () => []).add(c);
  }
  final courts = [
    for (final e in byCourt.entries)
      CourtMatters(
        courtNo: e.key,
        cases: [...e.value]..sort((a, b) {
          final i = ItemOrder.compare(a.itemNo, b.itemNo);
          return i != 0 ? i : _rank(a.listType).compareTo(_rank(b.listType));
        }),
        bench: groups[e.key]?.bench,
        judges: groups[e.key]?.judges ?? const [],
        sittingNotes: groups[e.key]?.sittingNotes ?? const [],
        sittingTime: groups[e.key]?.sittingTime,
        proceedingMode: groups[e.key]?.proceedingMode,
      ),
  ];
  courts.sort((a, b) {
    final i = ItemOrder.compare(a.orderMatter.itemNo, b.orderMatter.itemNo);
    return i != 0 ? i : ItemOrder.compareCourt(a.courtNo, b.courtNo);
  });
  return courts;
}

/// "Good afternoon · You have N tracked matters": the matters of the user's own advocate code and of every
/// favourite advocate on the hearing date (every list: daily, supplementary, weekly), each matter once
/// however many of them share it, plus custom alerts on items no tracked matter is already listed at.
int trackedMatterCount(Iterable<AdvocateCauseList?> lists, Iterable<CustomAlert> alerts) {
  final matters = dedupeAndSort([
    for (final l in lists)
      if (l != null && l.dateOfferedBySource) ...allListings(l),
  ]);
  final slots = {for (final c in matters) _slot(c.courtNo, listPrefix(c.listType), c.itemNo)};
  final alertSlots = {for (final a in alerts) _slot(a.courtNo, a.listPrefix, a.itemNo)}..removeAll(slots);
  return matters.length + alertSlots.length;
}

/// "Division Bench" for two or more judges, "Single Bench" for one; null when the bench is not known.
String? benchKind(List<String> judges, {required String single, required String division}) =>
    judges.isEmpty ? null : (judges.length > 1 ? division : single);
