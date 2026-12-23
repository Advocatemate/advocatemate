import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/external_links.dart';
import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../shared/court_repository.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';

final officialDetailsProvider = FutureProvider.autoDispose.family<Loaded<OfficialDetails>, String>(
  (ref, caseId) => ref.watch(courtRepositoryProvider).officialDetails(caseId),
);

/// Pull-to-refresh: asks the server to read the court's page again, then shows what it has.
Future<void> refreshOfficialDetails(WidgetRef ref, String caseId) async {
  try {
    await ref.read(courtRepositoryProvider).officialDetails(caseId, refresh: true);
  } catch (_) {
    // the section shows its own error and Retry
  }
  if (ref.context.mounted) ref.invalidate(officialDetailsProvider(caseId));
}

/// Field labels as on the reference app; the court gives these records in English only.
const _labels = {
  'case_number': 'Case number',
  'source_case_number': 'Source / SR number',
  'cino': 'CINO',
  'conversion_status': 'Conversion status',
  'scrutiny_officer_name': 'Scrutiny officer',
  'short_order_name': 'Short order',
  'number': 'Number',
  'filing_date': 'Filing date',
  'advocate_name': 'Advocate',
  'type': 'Type',
  'status': 'Status',
  'remarks': 'Remarks',
  'legacy_case_number': 'Legacy case number',
  'paper_type': 'Paper type',
  'order_text': 'Order',
  'relief_or_offence': 'Relief / offence',
  'order_date': 'Order date',
  'court_name': 'Court',
  'district': 'District',
  'ea_number': 'EA number',
  'judge_name': 'Judge',
  'decision_date': 'Decision date',
  'order_number': 'Order number',
  'document_name': 'Document',
};

typedef DetailSection = ({String key, String title, List<Map<String, dynamic>> records});

/// The sections of "Additional Case Details", in the reference app's order. The prayer is one record with a
/// 'text' field.
List<DetailSection> detailSections(AppLocalizations l, OfficialDetails o) {
  Map<String, dynamic> pick(List<String> keys) => {for (final k in keys) if (o.text(k) != null) k: o.text(k)};
  final prayer = o.text('prayer');
  final cino = pick(['cino', 'source_case_number']);
  final scrutiny = Map<String, dynamic>.from((o.details['scrutiny'] as Map?) ?? const {});
  return [
    (key: 'prayer', title: l.acdPrayer, records: [if (prayer != null) {'text': prayer}]),
    (key: 'iaSr', title: l.acdIaSr, records: o.records('ia_sr_filings')),
    (key: 'mp', title: l.acdMp, records: o.records('miscellaneous_petitions')),
    (key: 'usr', title: l.acdUsr, records: o.records('usr_filings')),
    (key: 'other', title: l.acdOther, records: o.records('other_filings')),
    (key: 'connected', title: l.acdConnected, records: o.records('connected_cases')),
    (key: 'lower', title: l.acdLower, records: o.records('lower_court_records')),
    (key: 'orders', title: l.acdOrders, records: o.records('orders')),
    (key: 'cino', title: l.acdCino, records: [if (cino.isNotEmpty) cino]),
    (key: 'scrutiny', title: l.acdScrutiny, records: [if (scrutiny.isNotEmpty) scrutiny]),
    (
      key: 'judges',
      title: l.acdHistoricalJudges,
      records: [for (final j in (o.details['historical_judges'] as List?) ?? const []) {'judge_name': j}],
    ),
  ];
}

String _value(String key, Object? v, String locale) =>
    key.endsWith('_date') ? Fmt.shortDate(v, locale: locale) : '$v';

/// Everything on the page as text, for the clipboard.
String caseDetailsText(AppLocalizations l, CaseDetails d, OfficialDetails? o, String locale) {
  final out = <String>[d.display];
  void line(String label, Object? v) {
    if (v != null && '$v'.isNotEmpty) out.add('$label: $v');
  }

  for (final e in d.information.entries) {
    if (e.value != null && e.value is! Map && e.value is! List) line(Fmt.humanise(e.key), _value(e.key, e.value, locale));
  }
  line(l.petitioner, d.parties['petitioner_summary']);
  line(l.respondent, d.parties['respondent_summary']);
  if (o != null) {
    for (final s in detailSections(l, o)) {
      if (s.records.isEmpty) continue;
      out.add('\n${s.title}');
      for (final r in s.records) {
        out.add([
          for (final e in r.entries)
            if (e.key == 'text') '${e.value}' else if (_labels[e.key] != null) '${_labels[e.key]}: ${_value(e.key, e.value, locale)}',
        ].join('\n'));
      }
    }
  }
  return out.join('\n');
}

/// "Additional Case Details": prayer, filings, connected cases, lower-court records, orders and the rest, from
/// the court's own case page. Each section opens on its own; one the court left empty says so.
class AdditionalCaseDetails extends ConsumerWidget {
  const AdditionalCaseDetails({super.key, required this.caseData});
  final CaseDetails caseData;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final provider = officialDetailsProvider(caseData.caseId);
    final value = ref.watch(provider);
    final loaded = value.value;
    final note = t.textTheme.bodySmall?.copyWith(color: tk.textSecondary);

    final List<Widget> body;
    if (loaded != null) {
      body = [
        if (loaded.fromCache || loaded.serverStale)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(l.acdStale, key: const Key('acd-stale'), style: note?.copyWith(color: tk.warning)),
          ),
        for (final s in detailSections(l, loaded.data)) _Section(section: s),
        const SizedBox(height: AppSpacing.sm),
        Text(
          [
            l.acdSource,
            if (loaded.fetchedAt != null) l.lastUpdated(Fmt.timestamp(loaded.fetchedAt, locale: context.localeName)),
          ].join('\n'),
          style: note,
        ),
      ];
    } else if (value.hasError && !value.isLoading) {
      final e = unwrapError(value.error!);
      final missing = e is ApiException && e.code == 'not_found';
      body = [
        Row(
          key: const Key('acd-error'),
          children: [
            Expanded(child: Text(missing ? l.acdNotFound : l.acdFailed, style: note)),
            if (!missing) TextButton(onPressed: () => ref.invalidate(provider), child: Text(l.retry)),
          ],
        ),
      ];
    } else {
      body = [
        Text(l.acdLoading, key: const Key('acd-loading'), style: note),
        const SizedBox(height: AppSpacing.sm),
        const LinearProgressIndicator(),
      ];
    }
    return SectionCard(
      key: const Key('additionalCaseDetails'),
      title: l.additionalCaseDetails,
      icon: AppIcons.info,
      trailing: IconButton(
        key: const Key('acd-copy'),
        tooltip: l.acdCopy,
        icon: const Icon(Icons.copy_rounded, size: 20),
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          await Clipboard.setData(ClipboardData(text: caseDetailsText(l, caseData, loaded?.data, context.localeName)));
          messenger.showSnackBar(SnackBar(content: Text(l.acdCopied)));
        },
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.section});
  final DetailSection section;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final n = section.records.length;
    return Theme(
      data: t.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: Key('acd-${section.key}'),
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(n > 1 ? '${section.title} ($n)' : section.title, style: t.textTheme.titleSmall),
        children: [
          if (n == 0)
            Text(l.acdNotProvided, style: t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary)),
          for (final (i, r) in section.records.indexed)
            Container(
              margin: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.sm),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
              decoration: BoxDecoration(color: tk.subtleFill, borderRadius: BorderRadius.circular(AppSpacing.radiusSm)),
              child: _Record(section: section.key, record: r),
            ),
        ],
      ),
    );
  }
}

class _Record extends ConsumerWidget {
  const _Record({required this.section, required this.record});
  final String section;
  final Map<String, dynamic> record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final prayer = record['text'];
    if (prayer != null) return SelectableText('$prayer', style: Theme.of(context).textTheme.bodyMedium);
    final order = Uri.tryParse('${record['document_url'] ?? ''}');
    final connected = section == 'connected' ? record['case_number'] as String? : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in record.entries)
          if (_labels[e.key] != null) LabelValue(_labels[e.key]!, _value(e.key, e.value, context.localeName)),
        if (order != null && order.isScheme('https') && order.host == 'aphc.gov.in')
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(AppIcons.pdf, size: 18),
              label: Text(l.acdViewOrder),
              onPressed: () => ref.read(openExternalLinkProvider)(order),
            ),
          ),
        if (connected != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push(Uri(path: '/case', queryParameters: {'number': connected}).toString()),
              child: Text(l.caseDetails),
            ),
          ),
      ],
    );
  }
}
