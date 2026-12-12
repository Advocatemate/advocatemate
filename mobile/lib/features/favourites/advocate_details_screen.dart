import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../shared/hearing_date.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../dashboard/cause_list_monitoring_card.dart' show monitoringFor;
import '../live_courts/favourite_live.dart';
import '../live_courts/live_courts_screen.dart' show liveBoardProvider;
import '../my_cause_list/my_cause_list_screen.dart';
import '../passed_over_list/passed_over_screen.dart';
import 'advocate_matters.dart';

String categoryLabel(BuildContext context, MatterCategory c) {
  final l = context.l10n;
  return switch (c) {
    MatterCategory.daily => l.catDaily,
    MatterCategory.supplementary => l.catSupplementary,
    MatterCategory.weekly => l.catWeekly,
    MatterCategory.passedOver => l.catPassedOver,
  };
}

/// A favourite advocate's matters on the hearing date, as on the reference's Favourite Advocate Details:
/// the publications with their matter counts, a header card with the advocate's Cause List PDF, the courts
/// ordered by earliest item, and the selected court's card: bench, sitting time and mode, live status,
/// then its matters (grouped by the list's headings), the court's sitting notes and the court's details.
class AdvocateDetailsScreen extends ConsumerStatefulWidget {
  const AdvocateDetailsScreen({super.key, required this.advocateCode, this.isoDate});
  final String advocateCode;

  /// The date to show; the hearing date when null.
  final String? isoDate;

  @override
  ConsumerState<AdvocateDetailsScreen> createState() => _AdvocateDetailsScreenState();
}

enum _CourtTab { cases, sittingNote, courtInfo }

class _AdvocateDetailsScreenState extends ConsumerState<AdvocateDetailsScreen> {
  MatterCategory? _category;
  String? _court;
  _CourtTab _tab = _CourtTab.cases;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final date = widget.isoDate ?? ref.watch(hearingDateProvider);
    final header = NavyListHeader(
      title: l.favouriteAdvocateDetails,
      subtitle: date == null ? null : Fmt.displayDate(date, locale: context.localeName),
      onRefresh: date == null
          ? null
          : () {
              ref.invalidate(advocateCauseListProvider((code: widget.advocateCode, date: date)));
              ref.invalidate(liveBoardProvider);
              ref.invalidate(publicationStatusProvider);
            },
    );
    if (date == null) {
      return _framed(header, const Expanded(child: Center(child: AppLoader())));
    }
    final key = (code: widget.advocateCode, date: date);
    final value = ref.watch(advocateCauseListProvider(key));
    final isToday = date == Fmt.isoDate(DateTime.now());
    final passed = isToday ? ref.watch(passedOverProvider(null)).value?.data : null;
    final board = ref.watch(liveBoardProvider).value?.data;
    final status = ref.watch(publicationStatusProvider).value?.data;
    final notSitting = status != null && status.listDate.startsWith(date)
        ? monitoringFor(status).notSittingCourts.toSet()
        : const <String>{};
    return _framed(
      header,
      Expanded(
        child: AsyncBody<Loaded<AdvocateCauseList>>(
          value: value,
          onRetry: () => ref.invalidate(advocateCauseListProvider(key)),
          builder: (loaded) => RefreshIndicator(
            onRefresh: () => refreshProvider(ref, advocateCauseListProvider(key)),
            child: _content(context, loaded, date, pendingPassedOver(passed), isToday ? board : null, notSitting),
          ),
        ),
      ),
    );
  }

  Widget _framed(Widget header, Widget body) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(body: Column(children: [header, body])),
  );

  Widget _content(
    BuildContext context,
    Loaded<AdvocateCauseList> loaded,
    String date,
    Set<String> passed,
    LiveBoard? board,
    Set<String> notSitting,
  ) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final data = loaded.data;
    final matters = AdvocateMatters.of(data, passedOver: passed);
    final name = data.advocateName ?? widget.advocateCode;
    final displayDate = Fmt.displayDate(date, locale: context.localeName);
    final category = _category != null && matters.count(_category!) > 0 ? _category! : matters.firstCategory;
    final courts = category == null ? const <CourtMatters>[] : matters.courts(category);
    final court = courts.firstWhere((c) => c.courtNo == _court, orElse: () => courts.isEmpty ? _none : courts.first);
    final boardCourt = board?.courts.where((c) => c.courtNo == court.courtNo).firstOrNull;

    final children = <Widget>[
      FreshnessBanner(loaded),
      Padding(
        padding: AppLayout.page(context, top: AppSpacing.md),
        child: Text(
          l.advMattersAcross(matters.total, matters.publications),
          key: const Key('advMattersAcross'),
          textAlign: TextAlign.center,
          style: t.textTheme.titleSmall?.copyWith(color: tk.textSecondary),
        ),
      ),
      Padding(
        padding: AppLayout.page(context, top: AppSpacing.xs),
        child: Wrap(
          key: const Key('advCategories'),
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            // Only the publications the advocate is listed in (as on the reference).
            for (final c in MatterCategory.values)
              if (matters.count(c) > 0)
                ChoiceChip(
                  key: Key('advCategory-${c.name}'),
                  label: Text(l.categoryCount(categoryLabel(context, c), matters.count(c))),
                  selected: category == c,
                  onSelected: (_) => setState(() {
                    _category = c;
                    _court = null;
                    _tab = _CourtTab.cases;
                  }),
                ),
          ],
        ),
      ),
      Padding(
        padding: AppLayout.page(context, top: AppSpacing.md),
        child: _HeaderCard(
          name: name,
          matters: category == null ? 0 : matters.count(category),
          courts: courts.length,
          date: displayDate,
          onPdf: () => context.push('/pdf?kind=office&date=$date&advocate=${widget.advocateCode}'),
        ),
      ),
    ];

    if (!data.dateOfferedBySource && data.totalCases == 0) {
      children.add(EmptyState(message: l.favouriteListNotOffered, icon: AppIcons.dateMissing));
    } else if (category == null) {
      children.add(EmptyState(message: l.advNoMattersOn(displayDate), icon: AppIcons.empty));
    } else {
      children.addAll([
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md),
          child: ChipStrip(
            key: const Key('advCourts'),
            children: [
              for (final c in courts)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('advCourt-${c.courtNo}'),
                    showCheckmark: false,
                    label: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.court(c.courtNo)),
                        // inherits the chip's label colour (white when selected); only smaller
                        Text(l.earliestItemLine(c.earliestItem), style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                    selected: c.courtNo == court.courtNo,
                    onSelected: (_) => setState(() {
                      _court = c.courtNo;
                      _tab = _CourtTab.cases;
                    }),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.sm),
          child: Text(
            date == Fmt.isoDate(DateTime.now())
                ? '${l.today} / ${l.listLabel(categoryLabel(context, category))}'
                : l.listLabel(categoryLabel(context, category)),
            textAlign: TextAlign.center,
            style: t.textTheme.titleSmall,
          ),
        ),
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.sm),
          child: _CourtCard(
            court: court,
            boardCourt: boardCourt,
            listPrefix: listPrefix(court.cases.first.listType),
            date: date,
            notSitting: notSitting.contains(court.courtNo),
            tab: _tab,
            onTab: (tab) => setState(() => _tab = tab),
          ),
        ),
      ]);
    }
    children.add(const SizedBox(height: AppSpacing.xxl));
    return ListView(padding: EdgeInsets.zero, physics: const AlwaysScrollableScrollPhysics(), children: children);
  }
}

const _none = CourtMatters(courtNo: '', cases: []);

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.name,
    required this.matters,
    required this.courts,
    required this.date,
    required this.onPdf,
  });
  final String name;
  final int matters;
  final int courts;
  final String date;
  final VoidCallback onPdf;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    return AppCard(
      key: const Key('advHeaderCard'),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        children: [
          Text(
            name,
            textAlign: TextAlign.center,
            style: t.textTheme.titleLarge?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusChip(l.mattersCount(matters)),
              StatusChip(l.courtsCount(courts), color: AppColors.success),
              StatusChip(date, color: AppColors.muted, icon: AppIcons.calendar),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('advCauseListPdf'),
            onPressed: onPdf,
            icon: const Icon(AppIcons.pdf, size: 18),
            label: Text(l.causeListPdf),
          ),
        ],
      ),
    );
  }
}

/// The selected court: bench, sitting time and mode (from the court's own list), live status, current
/// item, matched matters and earliest item; then the Cases / Sitting Note / Court Info tabs.
class _CourtCard extends StatelessWidget {
  const _CourtCard({
    required this.court,
    required this.boardCourt,
    required this.listPrefix,
    required this.date,
    required this.notSitting,
    required this.tab,
    required this.onTab,
  });
  final CourtMatters court;
  final BoardCourt? boardCourt;
  final String listPrefix;
  final String date;
  final bool notSitting;
  final _CourtTab tab;
  final ValueChanged<_CourtTab> onTab;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final kind = benchKind(court.judges, single: l.singleBench, division: l.divisionBench);
    final position = boardCourt == null ? null : boardPosition(boardCourt, listPrefix, court.earliestItem);
    final current = switch (boardCourt?.state) {
      'in_progress' => boardCourt!.currentItem ?? l.unavailable,
      'session_started' => l.sessionStarted,
      'not_in_session' => l.notInSession,
      _ => l.unavailable,
    };
    final live = courtLiveStatus(l, boardCourt?.state, notSitting: notSitting);
    final suggestion = notSitting ? l.suggestNotSitting : l.suggestProceed;
    final action = boardCourt?.state == 'in_progress' && boardCourt?.currentItem != null ? suggestion : l.suggestCheckLive;
    final note = t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary);

    final Widget content = switch (tab) {
      _CourtTab.cases => _CourtCases(court: court),
      _CourtTab.sittingNote => court.sittingNotes.isEmpty
          ? Text(l.sittingNoteNone, key: const Key('advSittingNoteNone'), style: note)
          : Column(
              key: const Key('advSittingNotes'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final n in court.sittingNotes)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: tk.subtleFill, borderRadius: BorderRadius.circular(12)),
                    child: Text(n, style: t.textTheme.bodyMedium),
                  ),
              ],
            ),
      _CourtTab.courtInfo => Column(
          key: const Key('advCourtInfo'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (label, value) in [
              (l.infoCourt, court.courtNo),
              (l.infoBenchType, kind ?? l.unavailable),
              (l.infoJudges, court.judges.isEmpty ? l.benchNotPublished : court.judges.join('\n')),
              (l.infoListHeading, court.cases.map((c) => c.stage).nonNulls.lastOrNull ?? l.headingUnavailable),
              (l.infoSittingTime, court.sittingTime ?? l.unavailable),
              (l.infoProceedingMode, court.proceedingMode ?? l.unavailable),
              (l.infoLiveStatus, live),
              (l.infoSuggestion, suggestion),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: t.textTheme.labelMedium?.copyWith(color: tk.textSecondary)),
                    Text(value, style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            if (listPrefix != 'W')
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: Key('advCourtPdf-${court.courtNo}'),
                  onPressed: () => context.push('/pdf?kind=court&court=${court.courtNo}&date=$date'),
                  icon: const Icon(AppIcons.pdf, size: 18),
                  label: Text(l.courtCauseListPdf),
                ),
              ),
          ],
        ),
    };

    return AppCard(
      key: Key('advCourtCard-${court.courtNo}'),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.court(court.courtNo).toUpperCase(), style: t.textTheme.headlineSmall?.copyWith(color: t.colorScheme.primary)),
          if (kind != null) Text(kind, key: const Key('advBenchKind'), style: t.textTheme.labelMedium),
          const SizedBox(height: 4),
          if (court.judges.isEmpty)
            Text(l.benchNotPublished, key: const Key('advBenchMissing'), style: note)
          else
            for (final j in court.judges)
              Text(j, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            key: const Key('advCourtFacts'),
            spacing: 6,
            runSpacing: 6,
            children: [
              if (court.sittingTime case final time?) StatusChip(time, color: AppColors.muted),
              if (court.proceedingMode case final mode?) StatusChip(mode, color: AppColors.muted),
              StatusChip(live, color: notSitting ? AppColors.warning : AppColors.muted),
              StatusChip(l.currentItemChip(current), color: AppColors.muted),
              StatusChip(l.matchedMattersChip(court.cases.length), color: AppColors.muted),
              StatusChip(l.earliestListedChip(court.earliestItem), color: AppColors.muted),
            ],
          ),
          if (position != null && (position.reached || position.ahead != null)) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              position.reached ? l.liveEtaNow : '${l.liveColAhead}: ${position.ahead}',
              style: t.textTheme.labelLarge?.copyWith(color: tk.goldText),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(l.suggestedAction(action), key: const Key('advSuggestedAction'), style: t.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          ChipStrip(
            key: const Key('advCourtTabs'),
            children: [
              for (final (tb, label) in [
                (_CourtTab.cases, l.tabCases),
                (_CourtTab.sittingNote, l.tabSittingNote),
                (_CourtTab.courtInfo, l.tabCourtInfo),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('advTab-${tb.name}'),
                    showCheckmark: false,
                    label: Text(label),
                    selected: tab == tb,
                    onSelected: (_) => onTab(tb),
                  ),
                ),
            ],
          ),
          const Divider(height: AppSpacing.lg),
          content,
        ],
      ),
    );
  }
}

/// The court's status line, as on the reference: "Court is not sitting" when the upload board says so,
/// the display board's state on the day, otherwise "Court is available.".
String courtLiveStatus(AppLocalizations l, String? boardState, {required bool notSitting}) {
  if (notSitting) return l.courtNotSitting;
  return switch (boardState) {
    'in_progress' => l.courtInSession,
    'session_started' => l.sessionStarted,
    _ => l.courtAvailable,
  };
}

/// The court's matters under the list's own headings (in item order), main matters as "Independent
/// matters" and sub-items (59.1 with 59) as "Connected matters".
class _CourtCases extends StatelessWidget {
  const _CourtCases({required this.court});
  final CourtMatters court;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final groups = <String, List<AdvocateListing>>{};
    for (final c in court.cases) {
      groups.putIfAbsent((c.stage ?? '').trim().isEmpty ? l.headingUnavailable : c.stage!.trim(), () => []).add(c);
    }
    Widget card(AdvocateListing c) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: CaseCard(
        key: Key('advMatter-${c.courtNo}-${c.itemNo}-${c.caseNumber ?? c.rawCase}'),
        itemNo: c.itemNo,
        courtNo: c.courtNo,
        caseNumber: c.caseNumber ?? c.rawCase,
        petitioner: c.petitioner,
        respondent: c.respondent,
        subtitle: [categoryLabel(context, categoryOf(c.listType)), if (c.application != null) c.application!].join(' · '),
        advocates: [...c.petitionerAdvocates, ...c.respondentAdvocates],
        onTap: c.caseNumber == null && c.caseId == null
            ? null
            : () => openCase(context, caseId: c.caseId, caseNumber: c.caseNumber),
      ),
    );
    final sub = t.textTheme.labelLarge?.copyWith(color: tk.textSecondary);
    return Column(
      key: const Key('advCourtCases'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final g in groups.entries) ...[
          Text(g.key, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)),
          const SizedBox(height: 4),
          for (final (label, items) in [
            (l.independentMatters, g.value.where((c) => !c.itemNo.contains('.')).toList()),
            (l.connectedMatters, g.value.where((c) => c.itemNo.contains('.')).toList()),
          ])
            if (items.isNotEmpty) ...[
              Text(label, style: sub),
              const SizedBox(height: 4),
              for (final c in items) card(c),
            ],
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
