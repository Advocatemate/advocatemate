import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../shared/hearing_date.dart';
import '../../shared/models/models.dart';
import '../../shared/personal_repository.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../favourites/favourites_screen.dart';
import '../my_cause_list/my_cause_list_screen.dart';
import 'current_item_sheet.dart';
import 'favourite_live.dart';

/// The user's custom alerts (their own watches on court items) for the hearing date; loading until the
/// hearing date is known.
final customAlertsProvider = FutureProvider.autoDispose<List<CustomAlert>>((ref) async {
  final date = ref.watch(hearingDateProvider);
  if (date == null) return Completer<List<CustomAlert>>().future;
  return ref.watch(personalRepositoryProvider).customAlerts(date);
});

/// Opens the case behind a listing: by its case id, else by its case number; says so when neither is known.
void openListingCase(BuildContext context, AdvocateListing listing) {
  if (listing.caseId == null && listing.caseNumber == null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.caseDetailsUnavailable)));
    return;
  }
  openCase(context, caseId: listing.caseId, caseNumber: listing.caseNumber);
}

/// "Add Custom Alert": court, exact item number and an optional label for the hearing date.
/// Returns true when an alert was saved.
Future<bool> showCustomAlertDialog(BuildContext context, WidgetRef ref, {List<String> courts = const []}) async {
  final saved = await showDialog<bool>(context: context, builder: (_) => _CustomAlertDialog(courts: courts));
  if (saved == true) ref.invalidate(customAlertsProvider);
  return saved == true;
}

class _CustomAlertDialog extends ConsumerStatefulWidget {
  const _CustomAlertDialog({required this.courts});
  final List<String> courts;

  @override
  ConsumerState<_CustomAlertDialog> createState() => _CustomAlertDialogState();
}

class _CustomAlertDialogState extends ConsumerState<_CustomAlertDialog> {
  final _item = TextEditingController();
  final _label = TextEditingController();
  final _courtText = TextEditingController();
  late String? _court = widget.courts.isEmpty ? null : widget.courts.first;
  bool _busy = false;
  String? _error;

  static final _itemRe = RegExp(r'^(?:[DdSs]\s*-\s*)?\d{1,4}(?:\.\d{1,3})?$');

  @override
  void dispose() {
    _item.dispose();
    _label.dispose();
    _courtText.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l = context.l10n;
    final court = widget.courts.isEmpty ? _courtText.text.trim() : _court;
    final item = _item.text.trim();
    if (court == null || court.isEmpty || int.tryParse(court) == null) {
      setState(() => _error = l.customAlertCourtRequired);
      return;
    }
    if (!_itemRe.hasMatch(item)) {
      setState(() => _error = l.customAlertItemInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(personalRepositoryProvider).addCustomAlert(
        courtNo: court,
        itemNo: item,
        label: _label.text.trim(),
        listDate: ref.read(hearingDateProvider),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = apiErrorText(context, unwrapError(e));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    return AlertDialog(
      key: const Key('customAlertDialog'),
      title: Text(l.addCustomAlert),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.hearingDate(Fmt.displayDate(ref.watch(hearingDateProvider) ?? DateTime.now(), locale: context.localeName)),
                key: const Key('customAlertHearingDate'), style: t.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            if (widget.courts.isNotEmpty)
              DropdownButtonFormField<String>(
                key: const Key('customAlertCourt'),
                initialValue: _court,
                decoration: InputDecoration(labelText: l.courtLabel),
                items: [for (final c in widget.courts) DropdownMenuItem(value: c, child: Text(l.court(c)))],
                onChanged: (v) => setState(() => _court = v),
              )
            else
              TextField(
                key: const Key('customAlertCourtText'),
                controller: _courtText,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                decoration: InputDecoration(labelText: l.courtLabel),
              ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('customAlertItem'),
              controller: _item,
              decoration: InputDecoration(labelText: l.itemNumberLabel, helperText: l.customAlertItemHelp, helperMaxLines: 2),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              key: const Key('customAlertLabel'),
              controller: _label,
              maxLength: 80,
              decoration: InputDecoration(labelText: l.optionalLabel),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(_error!, style: t.textTheme.bodySmall?.copyWith(color: context.tokens.danger)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l.cancel)),
        FilledButton(
          key: const Key('customAlertSave'),
          onPressed: _busy ? null : _save,
          child: _busy ? const AppLoader(size: 18, color: Colors.white) : Text(l.saveAlert),
        ),
      ],
    );
  }
}

/// Live display for the user's office: "Office" (every favourite advocate's matters in one table),
/// "Custom alerts", and one chip per favourite advocate.
class FavouriteLiveView extends ConsumerStatefulWidget {
  const FavouriteLiveView({
    super.key,
    required this.board,
    required this.refreshSeconds,
    required this.autoRefresh,
    this.alertsFocus = 0,
  });
  final Loaded<LiveBoard> board;
  final int refreshSeconds;
  final bool autoRefresh;

  /// Bumped by the screen after a custom alert is added, to show the Custom alerts table.
  final int alertsFocus;

  @override
  ConsumerState<FavouriteLiveView> createState() => _FavouriteLiveViewState();
}

const _office = '__office__';
const _alerts = '__alerts__';

class _FavouriteLiveViewState extends ConsumerState<FavouriteLiveView> {
  late String _filter = widget.alertsFocus > 0 ? _alerts : _office; // _office, _alerts or an advocate code

  @override
  void didUpdateWidget(FavouriteLiveView old) {
    super.didUpdateWidget(old);
    if (widget.alertsFocus != old.alertsFocus) _filter = _alerts;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final today = ref.watch(hearingDateProvider) ?? Fmt.isoDate(DateTime.now()); // the hearing date
    final board = widget.board.data;
    final favs = ref.watch(favouriteAdvocatesProvider);
    final alerts = ref.watch(customAlertsProvider);
    final favList = favs.value ?? const <FavouriteAdvocate>[];
    final sections = [
      for (final f in favList) (fav: f, list: ref.watch(advocateCauseListProvider((code: f.advocateCode, date: today)))),
    ];
    String nameOf(FavouriteAdvocate f, AdvocateCauseList? list) => f.advocateName ?? list?.advocateName ?? f.advocateCode;
    List<AdvocateListing> tracked(AdvocateCauseList? list) =>
        list == null || !list.dateOfferedBySource ? const [] : trackedListings(list);
    final office = officeRows([
      for (final s in sections) (name: nameOf(s.fav, s.list.value?.data), listings: tracked(s.list.value?.data)),
    ], board);
    final alertList = alerts.value ?? const <CustomAlert>[];
    final filter = _filter == _office || _filter == _alerts || favList.any((f) => f.advocateCode == _filter)
        ? _filter
        : _office;
    final note = t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary);

    Widget chip(String key, String value, IconData icon, String label) => ChoiceChip(
      key: Key(key),
      showCheckmark: false,
      avatar: Icon(icon, size: 16),
      label: Text(label),
      selected: filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );

    final Widget body;
    if (filter == _alerts) {
      body = switch (alerts) {
        AsyncError(:final error) => ErrorState(error: error, onRetry: () => ref.invalidate(customAlertsProvider)),
        AsyncData() when alertList.isEmpty => EmptyState(
          message: l.noCustomAlerts,
          icon: AppIcons.notifications,
          action: FilledButton.tonal(
            key: const Key('emptyAddCustomAlert'),
            onPressed: () => showCustomAlertDialog(context, ref, courts: _courts(board)),
            child: Text(l.addCustomAlert),
          ),
        ),
        AsyncData() => Padding(
          padding: AppLayout.page(context, top: AppSpacing.lg),
          child: LiveFavTable(
            rows: alertRows(alertList, board),
            onOpen: (r) => _alertSheet(context, r),
            advocateHeading: l.liveColLabel,
            onCurrent: (c) => _showCurrent(context, board, c),
          ),
        ),
        _ => const Padding(padding: EdgeInsets.all(AppSpacing.xl), child: Center(child: AppLoader())),
      };
    } else if (favs is AsyncError) {
      body = ErrorState(error: (favs as AsyncError).error, onRetry: () => ref.invalidate(favouriteAdvocatesProvider));
    } else if (favs is! AsyncData) {
      body = const Padding(padding: EdgeInsets.all(AppSpacing.xl), child: Center(child: AppLoader()));
    } else if (favList.isEmpty) {
      body = EmptyState(
        message: l.liveNoFavouriteAdvocates,
        icon: AppIcons.advocates,
        action: FilledButton.tonal(onPressed: () => context.push('/saved?tab=advocates'), child: Text(l.addFavouriteAdvocates)),
      );
    } else if (filter == _office) {
      final loading = sections.any((s) => s.list.isLoading && !s.list.hasValue);
      final waiting = [
        for (final s in sections)
          if (s.list.hasError || (s.list.value != null && !s.list.value!.data.dateOfferedBySource))
            (name: nameOf(s.fav, s.list.value?.data), error: s.list.hasError),
      ];
      body = Padding(
        padding: AppLayout.page(context, top: AppSpacing.lg),
        child: Column(
          key: const Key('liveOfficeTable'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (loading) const Padding(padding: EdgeInsets.only(bottom: AppSpacing.sm), child: LinearProgressIndicator()),
            if (office.isNotEmpty)
              LiveFavTable(
                rows: office,
                onOpen: (r) => openListingCase(context, r.listing!),
                onCurrent: (c) => _showCurrent(context, board, c),
              )
            else if (!loading)
              Text(l.officeNoMattersToday, style: note),
            for (final w in waiting)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text('${w.name}: ${w.error ? l.favouriteListError : l.favouriteListNotOffered}',
                    style: t.textTheme.bodySmall?.copyWith(color: tk.textSecondary)),
              ),
          ],
        ),
      );
    } else {
      final s = sections.firstWhere((s) => s.fav.advocateCode == filter);
      final list = s.list.value?.data;
      body = Padding(
        padding: AppLayout.page(context, top: AppSpacing.lg),
        child: _AdvocateSection(
          name: nameOf(s.fav, list),
          code: s.fav.advocateCode,
          list: s.list,
          rows: liveRows(tracked(list), board, advocateName: nameOf(s.fav, list)),
          onCurrent: (c) => _showCurrent(context, board, c),
          onRetry: () => ref.invalidate(advocateCauseListProvider((code: s.fav.advocateCode, date: today))),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppLayout.page(context),
          child: ChipStrip(
            children: [
              chip('liveOffice', _office, AppIcons.office, l.liveOfficeChip(office.length)),
              chip('liveAlerts', _alerts, AppIcons.notifications, l.liveAlertsChip(alertList.length)),
              for (final s in sections)
                chip('liveFav-${s.fav.advocateCode}', s.fav.advocateCode, AppIcons.advocate,
                    '${nameOf(s.fav, s.list.value?.data)} · ${liveRows(tracked(s.list.value?.data), board, advocateName: '').length}'),
            ],
          ),
        ),
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md),
          child: MonitoringBanner(
            fetchedAt: board.fetchedAt,
            seconds: widget.refreshSeconds,
            autoRefresh: widget.autoRefresh,
          ),
        ),
        // As on the reference: today (IST) has no accepted publication (a weekend or holiday), so the rows
        // are the next hearing date's matters and nothing is live yet.
        if (ref.watch(todayPublishedProvider) == false)
          Padding(
            padding: AppLayout.page(context, top: AppSpacing.sm),
            child: InfoBanner(
              key: const Key('liveWaitingPublication'),
              color: AppColors.muted,
              icon: AppIcons.clock,
              margin: EdgeInsets.zero,
              bold: false,
              text: l.liveWaitingPublication,
            ),
          ),
        body,
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md, bottom: AppSpacing.xl),
          child: Text(filter == _alerts ? l.customAlertsHint : l.liveTableHint,
              style: t.textTheme.bodySmall?.copyWith(color: tk.textTertiary)),
        ),
      ],
    );
  }

  List<String> _courts(LiveBoard board) => liveCourtNumbers(board);

  void _showCurrent(BuildContext context, LiveBoard board, String courtNo) {
    final c = board.courts.where((c) => c.courtNo == courtNo).firstOrNull;
    showCurrentItemSheet(context, c ?? BoardCourt(courtNo: courtNo, state: 'not_in_session'));
  }

  Future<void> _alertSheet(BuildContext context, LiveFavRow r) async {
    final l = context.l10n;
    final a = r.alert!;
    final t = Theme.of(context);
    final delete = await showModalBottomSheet<bool>(
      context: context,
      // Over the whole app: Live is a bottom-bar tab, and the bar would otherwise cover the sheet's button.
      useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true, // the alert's case details can be long
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.customAlertDetails, style: t.textTheme.labelLarge?.copyWith(color: context.tokens.goldText)),
              const SizedBox(height: 2),
              Text('${l.court(a.courtNo)} · ${l.itemNo(r.item)}', style: t.textTheme.titleLarge),
              if (a.label != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(a.label!, style: t.textTheme.bodyLarge)),
              if (a.bench != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(a.bench!, style: t.textTheme.bodySmall?.copyWith(color: context.tokens.textSecondary)),
                ),
              const SizedBox(height: AppSpacing.md),
              if (a.cases.isEmpty)
                Text(l.customAlertCasesUnavailable, key: const Key('customAlertNoCases'), style: t.textTheme.bodyMedium)
              else
                for (final c in a.cases)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: CaseCard(
                      key: Key('customAlertCase-${c.caseNumber ?? c.itemNo}'),
                      itemNo: c.itemNo,
                      caseNumber: c.caseNumber ?? '—',
                      petitioner: c.petitioner,
                      respondent: c.respondent,
                      subtitle: [
                        if (c.trackedAdvocates.isNotEmpty) l.trackedAdvocatesLabel(c.trackedAdvocates.join(', ')),
                        ?c.stage,
                        ?c.district,
                      ].join(' · '),
                      advocates: [...c.petitionerAdvocates, ...c.respondentAdvocates],
                      onTap: c.caseId == null && c.caseNumber == null
                          ? null
                          : () {
                              Navigator.pop(ctx, false);
                              openCase(context, caseId: c.caseId, caseNumber: c.caseNumber);
                            },
                    ),
                  ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusChip('${l.liveColCurrent}: ${r.current ?? '—'}'),
                  StatusChip('${l.liveColAhead}: ${r.ahead ?? '—'}', color: AppColors.warning),
                  StatusChip('${l.liveColEta}: ${r.reached ? l.liveEtaNow : (r.etaMinutes == null ? '—' : etaLabel(r.etaMinutes!))}',
                      color: AppColors.muted),
                  if (r.position.completed) StatusChip(l.caseCompleted, color: AppColors.success),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(l.customAlertSheetNote, style: t.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                key: const Key('deleteCustomAlert'),
                onPressed: () => Navigator.pop(ctx, true),
                icon: Icon(AppIcons.delete, color: context.tokens.danger),
                label: Text(l.deleteAlert, style: TextStyle(color: context.tokens.danger)),
              ),
            ],
          ),
        ),
      ),
    );
    if (delete != true || !mounted) return;
    try {
      await ref.read(personalRepositoryProvider).deleteCustomAlert(a.id);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
    ref.invalidate(customAlertsProvider);
  }
}

/// Court numbers on today's board, in number order (for the custom-alert court picker).
List<String> liveCourtNumbers(LiveBoard board) {
  final nums = {for (final c in board.courts) c.courtNo}.toList()
    ..sort((a, b) => (int.tryParse(a) ?? 9999).compareTo(int.tryParse(b) ?? 9999));
  return nums;
}

/// "Live monitoring active · Refreshes every N seconds · Last updated …" (green, as on the reference).
class MonitoringBanner extends StatelessWidget {
  const MonitoringBanner({super.key, required this.fetchedAt, required this.seconds, required this.autoRefresh});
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
    this.onCurrent,
  });
  final String name;
  final String code;
  final AsyncValue<Loaded<AdvocateCauseList>> list;
  final List<LiveFavRow> rows;
  final VoidCallback onRetry;
  final ValueChanged<String>? onCurrent;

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
      AsyncData() => LiveFavTable(
        rows: rows,
        onOpen: (r) => openListingCase(context, r.listing!),
        byCourt: true,
        onCurrent: onCurrent,
      ),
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
            TextButton(onPressed: () => context.push('/advocate/$code'), child: Text(l.viewDetails)),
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
const boardHeadFill = Color(0xFF263238);
const boardRowFill = Color(0xFFFFFFCC);
const boardRule = Color(0xFF1C1C1C);
const boardInk = Color(0xFF111111);
const boardBlue = Color(0xFF1F1FD6);
const boardGreen = Color(0xFF168A16);
const boardRed = Color(0xFFE21B1B);

/// One cell of a board table.
typedef BoardCell = ({String text, Color color, bool bold});

/// One item number in a board row's item cell, with what tapping it opens.
typedef BoardItem = ({String text, Key key, VoidCallback onTap, bool bold});

/// One row of a board table; [itemCell] (if set) is the tappable item-number column. With [items] the cell
/// lists several item numbers ("D-73, 156, 187"), each opening its own matter.
class BoardRow {
  const BoardRow({
    required this.key,
    required this.cells,
    this.onTap,
    this.semantics,
    this.itemCell,
    this.itemKey,
    this.items,
    this.currentCell,
    this.onCurrent,
  });
  final LocalKey key;
  final List<BoardCell> cells;
  final VoidCallback? onTap;
  final String? semantics;
  final int? itemCell;
  final Key? itemKey;
  final List<BoardItem>? items;

  /// The Curr column; tapping it calls [onCurrent] (what the court is hearing now) instead of [onTap].
  final int? currentCell;
  final VoidCallback? onCurrent;
}

/// Court-display-board table (dark header, pale yellow rows, black rules), shared by the live views.
class BoardTable extends StatelessWidget {
  const BoardTable({super.key, required this.heads, required this.flex, required this.rows, this.minWidth = 330});
  final List<String> heads;
  final List<double> flex;
  final List<BoardRow> rows;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.6);
    return LayoutBuilder(
      builder: (context, c) {
        final need = minWidth * textScale;
        final width = c.maxWidth < need ? need : c.maxWidth;
        final table = SizedBox(
          width: width,
          child: Material(
            color: boardRowFill,
            child: Table(
              border: TableBorder.all(color: boardRule, width: 1.2),
              columnWidths: {for (final (i, f) in flex.indexed) i: FlexColumnWidth(f)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: boardHeadFill),
                  children: [
                    for (final h in heads) Semantics(header: true, child: _Cell(h, color: Colors.white, bold: true, vertical: 13)),
                  ],
                ),
                for (final r in rows)
                  TableRow(
                    key: ValueKey(('row', r.key)),
                    children: [
                      for (final (i, cell) in r.cells.indexed)
                        if (i == r.itemCell && r.items != null && r.items!.length > 1)
                          _ItemsCell(r.items!, color: cell.color)
                        else if (i == r.currentCell && r.onCurrent != null)
                          Semantics(
                            button: true,
                            label: '${context.l10n.liveColCurrent} ${cell.text}',
                            excludeSemantics: true,
                            child: InkWell(
                              key: ValueKey<Object>(('curr', r.key)), // found in tests as ('curr', the row's key)
                              onTap: r.onCurrent,
                              child: _Cell(cell.text, color: cell.color, bold: cell.bold),
                            ),
                          )
                        else if (i == r.itemCell)
                          Semantics(
                            button: true,
                            label: cell.text,
                            excludeSemantics: true,
                            child: InkWell(
                              key: r.itemKey,
                              onTap: r.onTap,
                              child: _Cell(cell.text, color: cell.color, bold: cell.bold),
                            ),
                          )
                        else
                          TableRowInkWell(
                            // The row's key sits on its first cell, where finders and tools can see it.
                            key: i == 0 ? r.key : null,
                            onTap: r.onTap,
                            child: i == 0 && r.semantics != null
                                ? Semantics(
                                    label: r.semantics,
                                    excludeSemantics: true,
                                    child: _Cell(cell.text, color: cell.color, bold: cell.bold),
                                  )
                                : _Cell(cell.text, color: cell.color, bold: cell.bold),
                          ),
                    ],
                  ),
              ],
            ),
          ),
        );
        return width > c.maxWidth ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: table) : table;
      },
    );
  }
}

/// The live table, as on the reference: Pri | Ct | Adv | Curr | Item | Ahd | ETA with one row per item
/// (Office, custom alerts), or with [byCourt] Pri | Ct | Curr | Item | Ahd | ETA with one row per court and
/// all its items ("D-73, 156, 187"; one advocate's table). Tapping an item number opens that item; tapping
/// elsewhere in the row opens the row's next item.
class LiveFavTable extends StatelessWidget {
  const LiveFavTable({
    super.key,
    required this.rows,
    required this.onOpen,
    this.advocateHeading,
    this.byCourt = false,
    this.onCurrent,
  });
  final List<LiveFavRow> rows;
  final ValueChanged<LiveFavRow> onOpen;

  /// Tapping a row's Curr: what that court is hearing now (by court number).
  final ValueChanged<String>? onCurrent;

  /// One row per court (one advocate's table, where the Adv column would repeat the advocate).
  final bool byCourt;

  /// Heading of the third column (default "Adv"; "Label" for custom alerts).
  final String? advocateHeading;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BoardTable(
      heads: [
        l.liveColPriority,
        l.liveColCourt,
        if (!byCourt) advocateHeading ?? l.liveColAdvocate,
        l.liveColCurrent,
        l.liveColItem,
        l.liveColAhead,
        l.liveColEta,
      ],
      // By court, Item gets the most room: a court's items share its cell, two or three to a line.
      flex: byCourt ? const [0.8, 0.9, 1.35, 3.0, 1.1, 1.45] : const [0.9, 1.0, 2.0, 1.45, 1.55, 1.3, 1.6],
      rows: [
        for (final g in byCourt ? groupByCourt(rows) : [for (final r in rows) LiveCourtRow(priority: r.priority, items: [r])])
          () {
            final next = g.next;
            final first = g.items.first;
            final ahead = next.ahead?.toString() ?? '—';
            final eta = next.reached ? l.liveEtaNow : (next.etaMinutes == null ? '—' : etaLabel(next.etaMinutes!));
            final labels = g.itemLabels;
            return BoardRow(
              key: ValueKey('liveRow-${g.courtNo}-${first.item}-${first.listing?.caseNumber ?? first.listing?.rawCase ?? first.alert?.id}'),
              onTap: () => onOpen(next),
              semantics: l.liveRowSemantics(
                  g.priority, g.courtNo, g.items.map((r) => r.item).join(', '), g.current ?? '—', ahead, eta),
              itemCell: byCourt ? 3 : 4,
              currentCell: byCourt ? 2 : 3,
              onCurrent: onCurrent == null ? null : () => onCurrent!(g.courtNo),
              itemKey: Key('liveItem-${g.courtNo}-${first.item}'),
              items: [
                for (final (i, r) in g.items.indexed)
                  (text: labels[i], key: Key('liveItem-${r.courtNo}-${r.item}'), onTap: () => onOpen(r), bold: r.reached),
              ],
              cells: [
                (text: '${g.priority}', color: boardInk, bold: false),
                (text: g.courtNo, color: boardBlue, bold: false),
                // Several advocates one under another, so none has to shrink.
                if (!byCourt) (text: g.advocateNames.join('\n'), color: boardGreen, bold: false),
                (text: g.current ?? '—', color: g.current == null ? boardInk : boardGreen, bold: false),
                (text: labels.join(', '), color: boardRed, bold: first.reached),
                (text: ahead, color: boardInk, bold: false),
                (text: eta, color: next.reached ? boardGreen : boardInk, bold: next.reached),
              ],
            );
          }(),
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
          child: Text(text,
              maxLines: text.contains('\n') ? null : 1,
              textAlign: TextAlign.center,
              style: _boardText(context, color, bold)),
        ),
      ),
    );
  }
}

TextStyle? _boardText(BuildContext context, Color color, bool bold, {double size = 15}) =>
    Theme.of(context).textTheme.titleSmall?.copyWith(
      color: color,
      fontSize: size,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
      letterSpacing: size < 15 ? 0 : .2,
    );

/// An item cell with several item numbers ("D-73, 156, 187, 187.1"), wrapping onto more lines as on the
/// reference display; each number opens its own matter.
class _ItemsCell extends StatelessWidget {
  const _ItemsCell(this.items, {required this.color});
  final List<BoardItem> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
      child: Wrap(
        alignment: WrapAlignment.center,
        runAlignment: WrapAlignment.center,
        spacing: 3,
        children: [
          for (final (i, it) in items.indexed)
            Semantics(
              button: true,
              label: it.text,
              excludeSemantics: true,
              child: InkWell(
                key: it.key,
                onTap: it.onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  // A number too long for the column shrinks instead of breaking the table.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(i < items.length - 1 ? '${it.text},' : it.text,
                        maxLines: 1, style: _boardText(context, color, it.bold, size: items.length > 3 ? 13.5 : 15)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
