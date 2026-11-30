import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../favourites/favourites_screen.dart';
import '../my_cause_list/my_cause_list_screen.dart';
import 'favourite_live.dart';

/// Opens the case behind a listing: by its case id, else by its case number; says so when neither is known.
void openListingCase(BuildContext context, AdvocateListing listing) {
  if (listing.caseId == null && listing.caseNumber == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.caseDetailsUnavailable)));
    return;
  }
  openCase(context, caseId: listing.caseId, caseNumber: listing.caseNumber);
}

/// Live display for the user's favourite advocates: one section per advocate with their matters today
/// against the display board, in the board-style table.
class FavouriteLiveView extends ConsumerStatefulWidget {
  const FavouriteLiveView({super.key, required this.board, required this.refreshSeconds, required this.autoRefresh});
  final Loaded<LiveBoard> board;
  final int refreshSeconds;
  final bool autoRefresh;

  @override
  ConsumerState<FavouriteLiveView> createState() => _FavouriteLiveViewState();
}

class _FavouriteLiveViewState extends ConsumerState<FavouriteLiveView> {
  String? _advocate; // advocate code filter; null = all favourites

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final favs = ref.watch(favouriteAdvocatesProvider);
    return switch (favs) {
      AsyncData(value: final items) when items.isEmpty => EmptyState(
        message: l.liveNoFavouriteAdvocates,
        icon: AppIcons.advocates,
        action: FilledButton.tonal(onPressed: () => context.go('/saved'), child: Text(l.addFavouriteAdvocates)),
      ),
      AsyncData(value: final items) => _sections(context, items),
      AsyncError(:final error) => ErrorState(error: error, onRetry: () => ref.invalidate(favouriteAdvocatesProvider)),
      _ => const Padding(padding: EdgeInsets.all(AppSpacing.xl), child: Center(child: AppLoader())),
    };
  }

  Widget _sections(BuildContext context, List<FavouriteAdvocate> favs) {
    final l = context.l10n;
    final today = Fmt.isoDate(DateTime.now());
    final board = widget.board.data;
    final sections = [
      for (final f in favs)
        (
          fav: f,
          list: ref.watch(advocateCauseListProvider((code: f.advocateCode, date: today))),
        ),
    ];
    String nameOf(FavouriteAdvocate f, AdvocateCauseList? list) =>
        f.advocateName ?? list?.advocateName ?? f.advocateCode;
    List<LiveFavRow> rowsOf(FavouriteAdvocate f, AdvocateCauseList? list) =>
        list == null || !list.dateOfferedBySource ? const [] : liveRows(allListings(list), board, advocateName: nameOf(f, list));
    final total = sections.fold<int>(0, (n, s) => n + rowsOf(s.fav, s.list.value?.data).length);
    final selected = _advocate != null && favs.any((f) => f.advocateCode == _advocate) ? _advocate : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppLayout.page(context),
          child: ChipStrip(
            children: [
              ChoiceChip(
                key: const Key('liveFavAll'),
                showCheckmark: false,
                label: Text(l.liveFavouritesAll(total)),
                selected: selected == null,
                onSelected: (_) => setState(() => _advocate = null),
              ),
              for (final s in sections)
                ChoiceChip(
                  key: Key('liveFav-${s.fav.advocateCode}'),
                  showCheckmark: false,
                  avatar: const Icon(AppIcons.advocate, size: 16),
                  label: Text('${nameOf(s.fav, s.list.value?.data)} · ${rowsOf(s.fav, s.list.value?.data).length}'),
                  selected: selected == s.fav.advocateCode,
                  onSelected: (_) => setState(() => _advocate = s.fav.advocateCode),
                ),
            ],
          ),
        ),
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md),
          child: _MonitoringBanner(
            fetchedAt: board.fetchedAt,
            seconds: widget.refreshSeconds,
            autoRefresh: widget.autoRefresh,
          ),
        ),
        for (final s in sections)
          if (selected == null || selected == s.fav.advocateCode)
            Padding(
              padding: AppLayout.page(context, top: AppSpacing.lg),
              child: _AdvocateSection(
                name: nameOf(s.fav, s.list.value?.data),
                code: s.fav.advocateCode,
                list: s.list,
                rows: rowsOf(s.fav, s.list.value?.data),
                onRetry: () => ref.invalidate(advocateCauseListProvider((code: s.fav.advocateCode, date: today))),
              ),
            ),
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md, bottom: AppSpacing.xl),
          child: Text(l.liveTableHint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.textTertiary)),
        ),
      ],
    );
  }
}

/// "Live monitoring active · Refreshes every N seconds · Last updated …" (green, as on the reference).
class _MonitoringBanner extends StatelessWidget {
  const _MonitoringBanner({required this.fetchedAt, required this.seconds, required this.autoRefresh});
  final String fetchedAt;
  final int seconds;
  final bool autoRefresh;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final at = Fmt.parse(fetchedAt);
    final time = at == null ? '' : DateFormat('dd/MM/yyyy HH:mm:ss').format(at);
    final color = autoRefresh ? tk.success : tk.textSecondary;
    return Container(
      key: const Key('liveMonitoringBanner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(color.withValues(alpha: .10), t.colorScheme.surface),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(autoRefresh ? AppIcons.liveDot : AppIcons.stale, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              autoRefresh ? l.liveMonitoringActive(seconds, time) : l.liveMonitoringPaused(time),
              style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdvocateSection extends StatelessWidget {
  const _AdvocateSection({
    required this.name,
    required this.code,
    required this.list,
    required this.rows,
    required this.onRetry,
  });
  final String name;
  final String code;
  final AsyncValue<Loaded<AdvocateCauseList>> list;
  final List<LiveFavRow> rows;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final courts = rows.map((r) => r.courtNo).toSet().length;
    final note = t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary);
    final Widget body = switch (list) {
      AsyncData(:final value) when !value.data.dateOfferedBySource => Text(l.favouriteListNotOffered, style: note),
      AsyncData() when rows.isEmpty => Text(l.favouriteNoMattersToday, style: note),
      AsyncData() => LiveFavTable(rows: rows, onOpen: (r) => openListingCase(context, r.listing)),
      AsyncError() => Row(
        children: [
          Expanded(child: Text(l.favouriteListError, style: note)),
          TextButton(onPressed: onRetry, child: Text(l.retry)),
        ],
      ),
      _ => const LinearProgressIndicator(),
    };
    return Column(
      key: Key('liveFavSection-$code'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(name, style: t.textTheme.titleMedium?.copyWith(color: t.colorScheme.primary)),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/advocate/$code'),
              child: Text(l.viewDetails),
            ),
          ],
        ),
        if (rows.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text('${l.mattersAndCourts(rows.length, courts)} · ${l.advocateCode} $code', style: t.textTheme.bodySmall),
          ),
        body,
      ],
    );
  }
}

// Display-board colours from the reference design (same in light and dark: it mirrors a court board).
const _headFill = Color(0xFF263238);
const _rowFill = Color(0xFFFFFFCC);
const _rule = Color(0xFF1C1C1C);
const _ink = Color(0xFF111111);
const _blue = Color(0xFF1F1FD6);
const _green = Color(0xFF168A16);
const _red = Color(0xFFE21B1B);

/// The live table: Pri | Ct | Adv | Curr | Item | Ahd | ETA. Tapping a row or its item opens the case.
class LiveFavTable extends StatelessWidget {
  const LiveFavTable({super.key, required this.rows, required this.onOpen});
  final List<LiveFavRow> rows;
  final ValueChanged<LiveFavRow> onOpen;

  static const _flex = [0.9, 1.0, 2.0, 1.45, 1.55, 1.3, 1.6];
  static const _minWidth = 330.0;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.6);
    final heads = [
      l.liveColPriority,
      l.liveColCourt,
      l.liveColAdvocate,
      l.liveColCurrent,
      l.liveColItem,
      l.liveColAhead,
      l.liveColEta,
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final need = _minWidth * textScale;
        final width = c.maxWidth < need ? need : c.maxWidth;
        final table = SizedBox(
          width: width,
          child: Material(
            color: _rowFill,
            child: Table(
              border: TableBorder.all(color: _rule, width: 1.2),
              columnWidths: {for (final (i, f) in _flex.indexed) i: FlexColumnWidth(f)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: _headFill),
                  children: [
                    for (final h in heads)
                      Semantics(header: true, child: _Cell(h, color: Colors.white, bold: true, vertical: 13)),
                  ],
                ),
                for (final r in rows) _row(context, r),
              ],
            ),
          ),
        );
        return width > c.maxWidth
            ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: table)
            : table;
      },
    );
  }

  TableRow _row(BuildContext context, LiveFavRow r) {
    final l = context.l10n;
    final ahead = r.ahead?.toString() ?? '—';
    final eta = r.reached ? l.liveEtaNow : (r.etaMinutes == null ? '—' : etaLabel(r.etaMinutes!));
    void open() => onOpen(r);
    Widget cell(Widget child) => TableRowInkWell(onTap: open, child: child);
    return TableRow(
      key: ValueKey('liveRow-${r.courtNo}-${r.item}-${r.listing.caseNumber ?? r.listing.rawCase}'),
      children: [
        cell(Semantics(
          label: l.liveRowSemantics(r.priority, r.courtNo, r.item, r.current ?? '—', ahead, eta),
          excludeSemantics: true,
          child: _Cell('${r.priority}', color: _ink),
        )),
        cell(_Cell(r.courtNo, color: _blue)),
        cell(_Cell(r.advocateInitials, color: _green)),
        cell(_Cell(r.current ?? '—', color: r.current == null ? _ink : _green)),
        Semantics(
          button: true,
          label: '${l.liveColItem} ${r.item}',
          excludeSemantics: true,
          child: InkWell(
            key: Key('liveItem-${r.courtNo}-${r.item}'),
            onTap: open,
            child: _Cell(r.item, color: _red, bold: r.reached),
          ),
        ),
        cell(_Cell(ahead, color: _ink)),
        cell(_Cell(eta, color: r.reached ? _green : _ink, bold: r.reached)),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.text, {required this.color, this.bold = false, this.vertical = 18});
  final String text;
  final Color color;
  final bool bold;
  final double vertical;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: vertical),
      child: Center(
        // Long values shrink to fit the cell instead of breaking the table.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: color,
              fontSize: 15,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              letterSpacing: .2,
            ),
          ),
        ),
      ),
    );
  }
}
