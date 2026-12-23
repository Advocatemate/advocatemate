import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/item_order.dart';
import '../../core/loaded.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../court_wise_cases/court_wise_screen.dart';
import '../my_cause_list/my_cause_list_screen.dart';

/// The cause-list items the board is on: the item it shows ("D-78" or "D-78.1") and every sub-item of
/// the same main item, in item order. Items of another list are not matched.
List<ListingItem> runningItems(CourtListing listing, String boardItem) {
  final now = ItemOrder.parse(boardItem);
  if (now == null) return const [];
  return [
    for (final i in listing.items)
      if (ItemOrder.parse(i.itemNo)?[0] == now[0]) i,
  ]..sort((a, b) => ItemOrder.compare(a.itemNo, b.itemNo));
}

/// "D-78" -> "D"; an item without a list prefix is a daily list item.
String boardListType(String boardItem) {
  final i = boardItem.indexOf('-');
  return i <= 0 ? 'D' : boardItem.substring(0, i).trim().toUpperCase();
}

/// Tapping a court's Curr: what the court is hearing now, with the case details from that court's
/// synced cause list for today.
Future<void> showCurrentItemSheet(BuildContext context, BoardCourt court) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _CurrentItemSheet(court: court),
);

class _CurrentItemSheet extends ConsumerStatefulWidget {
  const _CurrentItemSheet({required this.court});
  final BoardCourt court;

  @override
  ConsumerState<_CurrentItemSheet> createState() => _CurrentItemSheetState();
}

class _CurrentItemSheetState extends ConsumerState<_CurrentItemSheet> {
  bool _opened = false;

  void _open(ListingItem i) {
    if (_opened) return;
    _opened = true;
    Navigator.pop(context);
    openCase(context, caseId: i.caseId, caseNumber: i.caseNumber);
  }

  @override
  Widget build(BuildContext context) {
    final court = widget.court;
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final item = court.state == 'in_progress' ? court.currentItem : null;
    final note = t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary);

    final Widget body;
    if (item == null) {
      body = Text(
        court.state == 'session_started' ? '${l.sessionStarted}. ${l.liveNoCurrentItem}' : l.liveNoCurrentItem,
        key: const Key('currentItemNone'),
        style: note,
      );
    } else {
      final key = (listType: boardListType(item), date: Fmt.isoDate(DateTime.now()), court: court.courtNo);
      final value = ref.watch(courtListingProvider(key));
      body = switch (value) {
        AsyncData(value: Loaded(:final data)) => () {
          final items = runningItems(data, item);
          if (items.isEmpty) return Text(l.liveCurrentNotInList(item), key: const Key('currentItemNotListed'), style: note);
          // One case only: nothing to choose, so go straight to its details (as on the reference).
          if (items.length == 1) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _open(items.single);
            });
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: CaseCard(
                    key: Key('currentItem-${i.itemNo}-${i.caseNumber}'),
                    itemNo: i.itemNo,
                    caseNumber: i.caseNumber,
                    petitioner: i.petitioner,
                    respondent: i.respondent,
                    subtitle: [?i.stage, ?i.district].join(' · '),
                    advocates: [...i.petitionerAdvocates, ...i.respondentAdvocates],
                    onTap: () => _open(i),
                  ),
                ),
            ],
          );
        }(),
        AsyncError(:final error) => ErrorState(error: error, onRetry: () => ref.invalidate(courtListingProvider(key))),
        _ => const Padding(padding: EdgeInsets.all(AppSpacing.lg), child: Center(child: AppLoader())),
      };
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.lg),
        child: Column(
          key: const Key('currentItemSheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.liveNowInCourt(court.courtNo), style: t.textTheme.titleLarge),
            if (item != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(l.liveBoardShowing(item), style: t.textTheme.labelLarge?.copyWith(color: tk.goldText)),
              ),
            if (court.coram != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(court.coram!, style: t.textTheme.bodySmall?.copyWith(color: tk.textSecondary)),
              ),
            const SizedBox(height: AppSpacing.md),
            body,
          ],
        ),
      ),
    );
  }
}
