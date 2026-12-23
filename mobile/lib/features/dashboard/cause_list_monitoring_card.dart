import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';

import '../../shared/hearing_date.dart';
import '../my_cause_list/my_cause_list_screen.dart' show advocateCauseListProvider;
import 'favourite_advocates_section.dart';

/// Statuses on APHC's upload board that mean the court is not sitting (same set as the backend).
const _notSittingStatuses = {'ON LEAVE', 'LEAVE', 'OD', 'NOT SITTING', 'NOT APPLICABLE', 'N/A', 'NA'};

/// Monitoring figures for a publication status: the server's when it sends them, otherwise worked out the
/// same way from the court-wise statuses (servers older than 1.0.3) with courts 1-35 as configured.
CauseListMonitoring monitoringFor(PublicationStatus s) {
  if (s.monitoring != null) return s.monitoring!;
  int key(String c) => int.tryParse(c) ?? 9999;
  final byCourt = {for (final c in s.courts) c.courtNo: c.status.trim().toUpperCase()};
  List<String> where(bool Function(String status) test) =>
      [for (final e in byCourt.entries) if (test(e.value)) e.key]..sort((a, b) => key(a).compareTo(key(b)));
  final uploaded = where((st) => st == 'UPLOADED');
  final notSitting = where(_notSittingStatuses.contains);
  final pending = where((st) => st != 'UPLOADED' && !_notSittingStatuses.contains(st));
  final configured = [for (var i = 1; i <= 35; i++) '$i'];
  final notObserved = [for (final c in configured) if (!byCourt.containsKey(c)) c];
  return CauseListMonitoring(
    configuredCourts: configured.length,
    observed: byCourt.length,
    uploaded: uploaded.length,
    pending: pending.length,
    notSitting: notSitting.length,
    notObserved: notObserved.length,
    pendingCourts: pending,
    notSittingCourts: notSitting,
    notObservedCourts: notObserved,
  );
}

/// "Cause List Monitoring": how far today's cause lists are published, court by court, from the APHC upload
/// board, plus the matters the user tracks.
///
/// While Home is on screen it follows the server on its own: the hearing date changes after the court rises,
/// and the tracked matters are read again when more courts' lists are uploaded.
class CauseListMonitoringCard extends ConsumerStatefulWidget {
  const CauseListMonitoringCard({super.key, this.refreshInterval = const Duration(minutes: 1)});
  final Duration refreshInterval;

  @override
  ConsumerState<CauseListMonitoringCard> createState() => _CauseListMonitoringCardState();
}

class _CauseListMonitoringCardState extends ConsumerState<CauseListMonitoringCard> with WidgetsBindingObserver {
  Timer? _timer;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(widget.refreshInterval, (_) => _refresh());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled; // false on the tabs that are not showing
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _refresh() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (!mounted || !_visible || (state != null && state != AppLifecycleState.resumed)) return;
    ref.invalidate(publicationStatusProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(publicationStatusProvider, (before, after) {
      final a = before?.value?.data, b = after.value?.data;
      if (a == null || b == null || a.listDate != b.listDate) return; // a new date reads its own lists
      if (monitoringFor(a).uploaded != monitoringFor(b).uploaded) ref.invalidate(advocateCauseListProvider);
    });
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final status = ref.watch(publicationStatusProvider);
    final tracked = watchTrackedMatters(ref);
    final data = status.value?.data;
    final m = data == null ? null : monitoringFor(data);
    final hearing = data == null ? null : Fmt.parse(data.listDate);
    final note = t.textTheme.bodySmall?.copyWith(color: tk.textSecondary, height: 1.35);
    String courts(List<String> list) => list.map(l.court).join(', ');

    final Widget body;
    if (m != null) {
      final tiles = [
        (key: 'configured', value: '${m.configuredCourts}', label: l.monConfigured),
        (key: 'observed', value: '${m.observed}', label: l.monObserved),
        (key: 'uploaded', value: '${m.uploaded}', label: l.monUploaded),
        (key: 'pending', value: '${m.pending}', label: l.monPending),
        (key: 'notObserved', value: '${m.notObserved}', label: l.monNotObserved),
        (key: 'notSitting', value: '${m.notSitting}', label: l.monNotSitting),
        (key: 'tracked', value: tracked.loading ? '…' : '${tracked.count}', label: l.monTracked),
      ];
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.sm),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _Figure(key: Key('mon-${tiles[i].key}'), value: tiles[i].value, label: tiles[i].label)),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: i + 1 < tiles.length
                          ? _Figure(key: Key('mon-${tiles[i + 1].key}'), value: tiles[i + 1].value, label: tiles[i + 1].label)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Text(l.monNote, style: note),
          if (m.notObservedCourts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.monNotObservedList(courts(m.notObservedCourts)), key: const Key('mon-notObservedList'), style: note),
            ),
          const SizedBox(height: AppSpacing.md),
          // As on the reference: the court numbers only (no judge or upload status).
          Text(l.monPendingAmongObserved(m.pendingCourts.length), style: t.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          if (m.pendingCourts.isEmpty)
            Text(l.monPendingCourtsNone, key: const Key('mon-pendingNone'), style: note)
          else
            Wrap(
              key: const Key('mon-pendingCourts'),
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in m.pendingCourts) StatusChip(l.court(c), key: Key('mon-pendingCourt-$c'), color: AppColors.muted),
              ],
            ),
          const SizedBox(height: AppSpacing.sm),
          if (m.notSittingCourts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.monNotSittingList(courts(m.notSittingCourts)), style: note),
            ),
        ],
      );
    } else if (status is AsyncError) {
      body = Row(
        key: const Key('mon-error'),
        children: [
          Expanded(child: Text(l.notYetAvailable, style: note)),
          TextButton(onPressed: () => ref.invalidate(publicationStatusProvider), child: Text(l.retry)),
        ],
      );
    } else {
      body = const Padding(padding: EdgeInsets.symmetric(vertical: AppSpacing.md), child: LinearProgressIndicator());
    }

    return AppCard(
      key: const Key('causeListMonitoringCard'),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l.causeListMonitoring, style: t.textTheme.titleLarge?.copyWith(color: t.colorScheme.primary)),
          ),
          if (hearing != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l.hearingDate(DateFormat('d MMMM yyyy', context.localeName).format(hearing)),
                  style: t.textTheme.bodyMedium),
            ),
          if (status.value case final v? when !v.isCurrent)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l.staleBanner, style: t.textTheme.bodySmall?.copyWith(color: tk.warning)),
            ),
          const SizedBox(height: AppSpacing.md),
          body,
          if (data?.fetchedAt != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              [
                l.monLastSync(Fmt.timestamp(data!.fetchedAt, locale: context.localeName)),
                if (data.nextCheckAt != null) l.monNextCheck(Fmt.timestamp(data.nextCheckAt, locale: context.localeName)),
              ].join('\n'),
              key: const Key('mon-checked'),
              style: note,
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({super.key, required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
      decoration: BoxDecoration(color: context.tokens.subtleFill, borderRadius: BorderRadius.circular(14)),
      child: Semantics(
        label: '$label: $value',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: t.textTheme.headlineSmall?.copyWith(color: t.colorScheme.primary, height: 1.1)),
            const SizedBox(height: 2),
            Text(label, style: t.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
