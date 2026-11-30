import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../core/loaded.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../favourites/favourites_screen.dart';
import '../live_courts/favourite_live.dart';
import '../my_cause_list/my_cause_list_screen.dart';

/// Home: the user's favourite advocates, each a compact card (as in the owner's reference): today's
/// matter and court counts, the courts in item-number order, and View Details for the full list.
class FavouriteAdvocatesSection extends ConsumerWidget {
  const FavouriteAdvocatesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = Theme.of(context);
    final favs = ref.watch(favouriteAdvocatesProvider);
    final header = Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: context.tokens.goldSoft, shape: BoxShape.circle),
          child: Icon(AppIcons.advocates, size: 18, color: context.tokens.goldText),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Semantics(header: true, child: Text(l.favouriteAdvocates, style: t.textTheme.titleLarge))),
        TextButton(
          onPressed: () => context.go('/saved'),
          style: TextButton.styleFrom(foregroundColor: context.tokens.goldText),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Text(l.viewAll), const SizedBox(width: 6), const Icon(AppIcons.arrowRight, size: 18)],
          ),
        ),
      ],
    );
    final today = Fmt.isoDate(DateTime.now());
    return Column(
      key: const Key('homeFavouriteAdvocates'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: AppSpacing.md),
        switch (favs) {
          AsyncData(value: final items) when items.isEmpty => AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.homeNoFavouriteAdvocates, style: t.textTheme.bodyMedium),
                const SizedBox(height: AppSpacing.md),
                FilledButton.tonal(onPressed: () => context.go('/saved'), child: Text(l.addFavouriteAdvocates)),
              ],
            ),
          ),
          AsyncData(value: final items) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final f in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _AdvocateCard(fav: f, date: today),
                ),
            ],
          ),
          AsyncError() => AppCard(
            child: Row(
              children: [
                Expanded(child: Text(l.errorGeneric, style: t.textTheme.bodyMedium)),
                TextButton(onPressed: () => ref.invalidate(favouriteAdvocatesProvider), child: Text(l.retry)),
              ],
            ),
          ),
          _ => const AppCard(child: LinearProgressIndicator()),
        },
      ],
    );
  }
}

class _AdvocateCard extends ConsumerWidget {
  const _AdvocateCard({required this.fav, required this.date});
  final FavouriteAdvocate fav;
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final key = (code: fav.advocateCode, date: date);
    final value = ref.watch(advocateCauseListProvider(key));
    final list = value.value?.data;
    final name = fav.advocateName ?? list?.advocateName ?? fav.advocateCode;
    final cases = list == null || !list.dateOfferedBySource ? const <AdvocateListing>[] : dedupeAndSort(allListings(list));
    final courts = <String>{for (final c in cases) c.courtNo}.toList(); // in item order
    final note = t.textTheme.bodyMedium?.copyWith(color: tk.textSecondary);

    final Widget body = switch (value) {
      AsyncData(value: Loaded(:final data)) when !data.dateOfferedBySource => Text(l.favouriteListNotOffered, style: note),
      AsyncData() when cases.isEmpty => Text(l.favouriteNoMattersToday, style: note),
      AsyncData() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.mattersAndCourts(cases.length, courts.length), style: note),
          const SizedBox(height: AppSpacing.sm),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final c in courts) _CourtPill(l.court(c))],
          ),
        ],
      ),
      AsyncError() => Row(
        children: [
          Expanded(child: Text(l.favouriteListError, style: note)),
          TextButton(onPressed: () => ref.invalidate(advocateCauseListProvider(key)), child: Text(l.retry)),
        ],
      ),
      _ => const Padding(padding: EdgeInsets.symmetric(vertical: AppSpacing.sm), child: LinearProgressIndicator()),
    };

    return AppCard(
      key: Key('homeFav-${fav.advocateCode}'),
      radius: 20,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: t.textTheme.titleMedium?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpacing.sm),
          body,
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
              key: Key('homeFavDetails-${fav.advocateCode}'),
              onPressed: () => context.push('/advocate/${fav.advocateCode}'),
              style: FilledButton.styleFrom(
                backgroundColor: tk.subtleFill,
                foregroundColor: t.colorScheme.primary,
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                shape: const StadiumBorder(),
              ),
              child: Text(l.viewDetails),
            ),
          ),
        ],
      ),
    );
  }
}

class _CourtPill extends StatelessWidget {
  const _CourtPill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: tk.subtleFill,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tk.cardBorder),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
    );
  }
}
