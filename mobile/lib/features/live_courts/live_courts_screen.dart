import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../shared/court_repository.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../favourites/favourites_screen.dart';
import '../my_cause_list/my_cause_list_screen.dart';
import '../../core/providers.dart';
import '../settings/app_settings.dart';
import 'current_item_sheet.dart';
import 'favourite_live_view.dart';

enum LiveView { allCourts, favourites }

const _emptyBoard = LiveBoard(fetchedAt: '', ageSeconds: 0, stale: true, isCurrent: false);

final liveBoardProvider = FutureProvider.autoDispose<Loaded<LiveBoard>>((ref) => ref.watch(courtRepositoryProvider).liveBoard());

/// The app only reads the backend's snapshot; the backend alone polls APHC.
class LiveCourtsScreen extends ConsumerStatefulWidget {
  const LiveCourtsScreen({
    super.key,
    this.refreshInterval = const Duration(seconds: 10), // the backend reads the court board every 10 s
    this.initialView = LiveView.allCourts,
  });
  final Duration refreshInterval;
  final LiveView initialView;

  @override
  ConsumerState<LiveCourtsScreen> createState() => _LiveCourtsScreenState();
}

class _LiveCourtsScreenState extends ConsumerState<LiveCourtsScreen> {
  Timer? _timer;
  String? _court;
  late LiveView _view = widget.initialView;
  int _alertsFocus = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reopen the view used last time (only when the caller did not ask for a specific one).
    if (!_restored && widget.initialView == LiveView.allCourts) {
      _restored = true;
      if (ref.read(preferencesProvider).liveView == LiveView.favourites.name) _view = LiveView.favourites;
    }
    // Tabs that are not shown have tickers muted; coming back to the tab refreshes straight away.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible && !_visible) {
      // Not during this build: refresh once the frame is done.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(liveBoardProvider);
      });
    }
    _visible = visible;
  }

  bool _restored = false;
  bool _visible = true;

  void _setView(LiveView v) {
    setState(() => _view = v);
    ref.read(preferencesProvider).setLiveView(v.name);
  }

  Future<void> _addAlert(List<String> courts) async {
    final saved = await showCustomAlertDialog(context, ref, courts: courts);
    if (!saved || !mounted) return;
    _setView(LiveView.favourites);
    setState(() => _alertsFocus++);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.customAlertSaved)));
  }

  Future<void> _refresh() async {
    if (_view == LiveView.favourites) {
      ref.invalidate(favouriteAdvocatesProvider);
      ref.invalidate(advocateCauseListProvider);
      ref.invalidate(customAlertsProvider);
    }
    await refreshProvider(ref, liveBoardProvider);
  }

  Widget _switcher(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: AppLayout.page(context, top: AppSpacing.md),
      child: SegmentedButton<LiveView>(
        key: const Key('liveViewSwitch'),
        showSelectedIcon: false,
        expandedInsets: EdgeInsets.zero,
        segments: [
          ButtonSegment(value: LiveView.allCourts, label: Text(l.liveAllCourts), icon: const Icon(AppIcons.court)),
          ButtonSegment(
            value: LiveView.favourites,
            label: Text(l.liveFavouriteAdvocates),
            icon: const Icon(AppIcons.advocates),
          ),
        ],
        selected: {_view},
        onSelectionChanged: (s) => _setView(s.first),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.refreshInterval, (_) {
      // As a bottom-bar tab this screen stays alive behind the others: refresh only while it is shown.
      if (_visible && ref.read(appSettingsProvider).liveAutoRefresh) ref.invalidate(liveBoardProvider);
    });
  }


  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final settings = ref.watch(appSettingsProvider);
    final value = ref.watch(liveBoardProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.liveCourtsShort), // short, as on the reference, so Custom Alert fits beside it
        actions: [
          TextButton.icon(
            key: const Key('customAlertButton'),
            onPressed: () => _addAlert(liveCourtNumbers(value.value?.data ?? _emptyBoard)),
            icon: const Icon(AppIcons.addAlert, size: 20),
            label: Text(l.customAlertButton),
          ),
          IconButton(
            tooltip: l.refresh,
            icon: const Icon(AppIcons.refresh),
            onPressed: _refresh,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: AsyncBody<Loaded<LiveBoard>>(
        value: value,
        onRetry: () => ref.invalidate(liveBoardProvider),
        builder: (loaded) {
          final b = loaded.data;
          final current = b.isCurrent && !b.stale && !loaded.fromCache;
          final courts = _court == null ? b.courts : b.courts.where((c) => c.courtNo == _court).toList();
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (!current)
                  InfoBanner(
                    key: const Key('liveStaleBanner'),
                    color: tk.danger,
                    icon: AppIcons.warning,
                    text: b.note ?? l.liveStaleBanner,
                  ),
                _switcher(context),
                if (_view == LiveView.favourites)
                  FavouriteLiveView(
                    board: loaded,
                    refreshSeconds: widget.refreshInterval.inSeconds,
                    autoRefresh: settings.liveAutoRefresh,
                    alertsFocus: _alertsFocus,
                  )
                else ...[
                Padding(
                  padding: AppLayout.page(context, top: AppSpacing.md),
                  child: AppCard(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            StatusChip(
                              current ? l.liveCurrent : l.liveNotCurrent,
                              color: current ? AppColors.success : AppColors.danger,
                              icon: current ? AppIcons.liveDot : AppIcons.stale,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l.lastUpdated(Fmt.timestamp(b.fetchedAt, locale: context.localeName)),
                                style: t.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Divider(height: 1),
                        Row(
                          children: [
                            Icon(AppIcons.sync, size: 16, color: tk.textSecondary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l.autoRefresh,
                                style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
                              ),
                            ),
                            Switch(
                              value: settings.liveAutoRefresh,
                              onChanged: (v) => ref.read(appSettingsProvider.notifier).setLiveAutoRefresh(v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (b.courts.length > 1)
                  Padding(
                    padding: AppLayout.page(context, top: AppSpacing.xs),
                    child: ChipStrip(
                      children: [
                        ChoiceChip(
                          key: const Key('filterAll'),
                          label: Text(l.filterAll),
                          selected: _court == null,
                          onSelected: (_) => setState(() => _court = null),
                        ),
                        for (final c in b.courts)
                          ChoiceChip(
                            label: Text(c.courtNo),
                            selected: _court == c.courtNo,
                            onSelected: (_) => setState(() => _court = c.courtNo),
                          ),
                      ],
                    ),
                  ),
                Padding(
                  padding: AppLayout.page(context, top: AppSpacing.md, bottom: AppSpacing.sm),
                  child: _AllCourtsTable(courts: courts, current: current),
                ),
                Padding(
                  padding: AppLayout.page(context, bottom: AppSpacing.sm),
                  child: Text(l.allCourtsTableHint, style: t.textTheme.bodySmall?.copyWith(color: tk.textTertiary)),
                ),
                if (b.source != null)
                  Padding(
                    padding: AppLayout.page(context, bottom: AppSpacing.xl),
                    child: Text(l.source(b.source!), style: t.textTheme.bodySmall?.copyWith(color: tk.textTertiary)),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// All courts as a board table: Ct | Curr | Status | Kept back | Bench. A row opens the court's daily list.
class _AllCourtsTable extends StatelessWidget {
  const _AllCourtsTable({required this.courts, required this.current});
  final List<BoardCourt> courts;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final today = Fmt.isoDate(DateTime.now());
    final faded = current ? null : boardInk.withValues(alpha: .45);
    return BoardTable(
      key: const Key('allCourtsTable'),
      heads: [l.liveColCourt, l.liveColCurrent, l.liveColStatus, l.keptBack, l.liveColBench],
      flex: const [0.8, 1.3, 1.9, 1.5, 1.3],
      rows: [
        for (final c in courts)
          BoardRow(
            key: ValueKey('courtRow-${c.courtNo}'),
            onTap: () => context.push('/court/D/${c.courtNo}?date=$today'),
            currentCell: 1,
            onCurrent: () => showCurrentItemSheet(context, c),
            semantics: '${l.court(c.courtNo)}, ${switch (c.state) {
              'not_in_session' => l.notInSession,
              'session_started' => l.sessionStarted,
              _ => '${l.currentItem} ${c.currentItem ?? ''}',
            }}${current ? '' : ', ${l.liveNotCurrent}'}',
            cells: [
              (text: c.courtNo, color: faded ?? boardBlue, bold: false),
              (
                text: c.state == 'in_progress' ? (c.currentItem ?? '—') : '—',
                color: faded ?? (c.state == 'in_progress' ? boardGreen : boardInk),
                bold: c.state == 'in_progress',
              ),
              (
                text: switch (c.state) {
                  'not_in_session' => l.notInSession,
                  'session_started' => l.sessionStarted,
                  _ => l.liveInSession,
                },
                color: faded ?? boardInk,
                bold: false,
              ),
              (text: c.keptBack ?? '—', color: faded ?? boardRed, bold: false),
              (text: c.coram ?? '—', color: faded ?? boardInk, bold: false),
            ],
          ),
      ],
    );
  }
}
