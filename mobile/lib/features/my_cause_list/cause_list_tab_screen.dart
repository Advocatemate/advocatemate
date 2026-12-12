import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/external_links.dart';
import '../../shared/hearing_date.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../authentication/session_controller.dart';
import '../favourites/advocate_matters.dart';
import '../favourites/favourites_screen.dart';
import 'my_cause_list_screen.dart';

/// APHC pages the reference's Cause List tools open.
final advanceCauseListUri = Uri.parse('https://aphc.gov.in/Hcdbs/searchdates.action');

/// The "Cause List" tab, as on the reference: one card per advocate (the user's own code, then the
/// favourites) with the hearing date's matter and court counts and the first court and item, each opening
/// that advocate's cause list or PDF; then the Cause List Tools.
class CauseListTabScreen extends ConsumerWidget {
  const CauseListTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final me = ref.watch(currentMeProvider);
    final own = me?.advocateCode;
    final favs = ref.watch(favouriteAdvocatesProvider);
    final hearing = ref.watch(hearingDateProvider);
    final date = hearing == null ? null : DateTime.tryParse(hearing);
    final advocates = <({String code, String? name})>[
      if (own != null) (code: own, name: me?.advocateName),
      for (final f in favs.value ?? const <FavouriteAdvocate>[])
        if (f.advocateCode != own) (code: f.advocateCode, name: f.advocateName),
    ];

    Future<void> openAdvance() async {
      final opened = await ref.read(openExternalLinkProvider)(advanceCauseListUri);
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.linkOpenFailed('$advanceCauseListUri'))));
      }
    }

    final children = <Widget>[
      Padding(
        padding: AppLayout.page(context, top: AppSpacing.lg),
        child: Text(l.favouriteAdvocates, style: t.textTheme.titleLarge?.copyWith(color: t.colorScheme.primary)),
      ),
      Padding(
        padding: AppLayout.page(context, top: 2),
        child: Text(
          [if (date != null) DateFormat('dd/MM/yyyy').format(date), l.causeListSelectAdvocate].join(' · '),
          key: const Key('causeListDate'),
          style: t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary),
        ),
      ),
      if (hearing == null || (favs.isLoading && !favs.hasValue))
        const Padding(padding: EdgeInsets.all(AppSpacing.xl), child: Center(child: AppLoader()))
      else if (advocates.isEmpty)
        EmptyState(
          message: l.liveNoFavouriteAdvocates,
          icon: AppIcons.advocates,
          action: FilledButton.tonal(
            onPressed: () => context.push('/saved?tab=advocates'),
            child: Text(l.addFavouriteAdvocates),
          ),
        )
      else
        for (final a in advocates)
          Padding(
            padding: AppLayout.page(context, top: AppSpacing.md),
            child: _AdvocateListCard(code: a.code, name: a.name, isoDate: hearing),
          ),
      Padding(
        padding: AppLayout.page(context, top: AppSpacing.xl),
        child: Text(l.causeListTools, style: t.textTheme.titleLarge?.copyWith(color: t.colorScheme.primary)),
      ),
      for (final tool in [
        // The lists under More, then the reference's two APHC tools.
        (key: 'toolDaily', icon: AppIcons.daily, title: l.dailyCauseList, sub: l.toolDailyHint,
            onTap: () => context.push('/cause-list/daily${hearing == null ? '' : '?date=$hearing'}')),
        (key: 'toolWeekly', icon: AppIcons.weekly, title: l.weeklyCauseList, sub: l.toolWeeklyHint,
            onTap: () => context.push('/cause-list/weekly')),
        (key: 'toolSupplementary', icon: AppIcons.supplementary, title: l.supplementaryCauseList,
            sub: l.toolSupplementaryHint,
            onTap: () => context.push('/cause-list/supplementary${hearing == null ? '' : '?date=$hearing'}')),
        (key: 'toolPassedOver', icon: AppIcons.passedOver, title: l.passedOverList, sub: l.toolPassedOverHint,
            onTap: () => context.push('/cause-list/passed-over')),
        (key: 'toolAdvance', icon: AppIcons.advocateSearch, title: l.advanceCauseList, sub: l.toolAdvanceHint,
            onTap: openAdvance),
        (key: 'toolDownload', icon: AppIcons.download, title: l.downloadCauseList, sub: l.toolDownloadHint,
            onTap: () => context.push('/pdf?kind=weekly')),
      ])
        Padding(
          padding: AppLayout.page(context, top: AppSpacing.md - 2),
          child: AppCard(
            key: Key(tool.key),
            radius: 16,
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            onTap: tool.onTap,
            child: Row(
              children: [
                Icon(tool.icon, color: t.colorScheme.primary, size: 22),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tool.title, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)),
                      const SizedBox(height: 2),
                      Text(tool.sub, style: t.textTheme.bodySmall?.copyWith(color: tk.textSecondary)),
                    ],
                  ),
                ),
                Icon(AppIcons.chevronRight, size: 18, color: tk.textTertiary),
              ],
            ),
          ),
        ),
      const SizedBox(height: AppSpacing.xxl),
    ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NavyListHeader(
              title: l.navCauseList,
              onRefresh: () {
                ref.invalidate(publicationStatusProvider);
                for (final a in advocates) {
                  if (hearing != null) ref.invalidate(advocateCauseListProvider((code: a.code, date: hearing)));
                }
              },
            ),
            Expanded(
              child: ListView(
                key: const Key('causeListTab'),
                padding: EdgeInsets.zero,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One advocate on the hearing date, as on the reference: "6 matters · 4 courts · First: Court 6 · Item 30"
/// for the first publication they are listed in (daily before supplementary and weekly).
class _AdvocateListCard extends ConsumerWidget {
  const _AdvocateListCard({required this.code, required this.name, required this.isoDate});
  final String code;
  final String? name;
  final String isoDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final key = (code: code, date: isoDate);
    final value = ref.watch(advocateCauseListProvider(key));
    final list = value.value?.data;
    final matters = AdvocateMatters.of(list);
    final category = matters.firstCategory;
    final courts = category == null ? const <CourtMatters>[] : matters.courts(category);
    final count = category == null ? 0 : matters.count(category);
    final note = t.textTheme.bodySmall?.copyWith(color: tk.textSecondary);

    final Widget summary;
    if (value.isLoading && !value.hasValue) {
      summary = const LinearProgressIndicator();
    } else if (value.hasError && !value.hasValue) {
      summary = Row(
        children: [
          Expanded(child: Text(l.favouriteListError, style: note)),
          TextButton(onPressed: () => ref.invalidate(advocateCauseListProvider(key)), child: Text(l.retry)),
        ],
      );
    } else if (list != null && !list.dateOfferedBySource) {
      summary = Text(l.favouriteListNotOffered, style: note);
    } else {
      summary = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StatusChip(l.mattersCount(count)),
          StatusChip(l.courtsCount(courts.length), color: AppColors.success),
          if (courts.isNotEmpty)
            StatusChip(l.firstCourtItem(l.court(courts.first.courtNo), courts.first.earliestItem), color: AppColors.muted),
        ],
      );
    }

    return AppCard(
      key: Key('causeListCard-$code'),
      radius: 18,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name ?? list?.advocateName ?? code,
            style: t.textTheme.titleMedium?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          summary,
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: Key('causeListPdf-$code'),
                onPressed: () => context.push('/pdf?kind=office&date=$isoDate&advocate=$code'),
                icon: const Icon(AppIcons.pdf, size: 18),
                label: Text(l.causeListPdf),
              ),
              FilledButton.icon(
                key: Key('causeListView-$code'),
                onPressed: () => context.push('/advocate/$code?date=$isoDate'),
                icon: const Icon(AppIcons.arrowRight, size: 18),
                label: Text(l.viewCauseList),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
