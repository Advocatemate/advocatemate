import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../shared/hearing_date.dart';
import '../../shared/personal_repository.dart';
import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import '../authentication/session_controller.dart';
import '../favourites/favourites_screen.dart';
import '../my_cause_list/my_cause_list_screen.dart';
import '../../shared/widgets/brand_art.dart';
import '../live_courts/favourite_live_view.dart';
import '../live_courts/live_courts_screen.dart' show liveBoardProvider;
import 'cause_list_monitoring_card.dart';
import 'favourite_advocates_section.dart';

final unreadCountProvider = FutureProvider.autoDispose<int>(
  (ref) async => (await ref.watch(personalRepositoryProvider).notifications(unreadOnly: true)).unreadCount,
);

const _soft = Color(0xFFC9D2E0);

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentMeProvider);
    final today = DateTime.now();
    final code = me?.advocateCode;
    final unread = ref.watch(unreadCountProvider).value ?? 0;
    final g = AppLayout.gutter(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(publicationStatusProvider);
            ref.invalidate(liveBoardProvider);
            ref.invalidate(unreadCountProvider);
            ref.invalidate(favouriteAdvocatesProvider);
            ref.invalidate(customAlertsProvider);
            // every advocate's list on Home: the user's own and each favourite advocate's
            ref.invalidate(advocateCauseListProvider);
          },
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _Hero(name: me?.displayName ?? me?.advocateName ?? me?.googleEmail ?? '', code: code, unread: unread, today: today),
              Padding(
                padding: EdgeInsets.fromLTRB(g, AppSpacing.md, g, AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FadeSlideIn(child: TrackedMattersCard()),
                    const SizedBox(height: AppSpacing.lg),
                    const FadeSlideIn(order: 1, child: CauseListMonitoringCard()),
                    const SizedBox(height: AppSpacing.xl),
                    const FadeSlideIn(order: 2, child: FavouriteAdvocatesSection()),
                    const SizedBox(height: AppSpacing.xs),
                    const FadeSlideIn(order: 3, child: OfficePdfCard()),
                    const SizedBox(height: AppSpacing.lg + 4),
                    const FadeSlideIn(order: 4, child: _JusticeBanner()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Navy header: brand, notifications, avatar, welcome, advocate code and date over a courthouse.
class _Hero extends StatelessWidget {
  const _Hero({required this.name, required this.code, required this.unread, required this.today});
  final String name;
  final String? code;
  final int unread;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    final tk = context.tokens;
    final g = AppLayout.gutter(context);
    final appName = l.appName;
    final split = appName.endsWith('Mate') ? appName.length - 4 : appName.length;
    return CustomPaint(
      painter: HeroBackgroundPainter(top: tk.heroTop, bottom: tk.heroBottom, curve: 44),
      child: Stack(
        children: [
          Positioned.fill(
            child: HeroPhoto(top: tk.heroTop, bottom: tk.heroBottom, curve: 44),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(g, AppSpacing.md, g, 64),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const BrandMark(size: 52, shadow: false),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: appName.substring(0, split)),
                                  TextSpan(
                                    text: appName.substring(split),
                                    style: const TextStyle(color: AppColors.gold),
                                  ),
                                ],
                              ),
                              style: t.textTheme.headlineSmall?.copyWith(color: Colors.white, letterSpacing: .2),
                            ),
                            Text(l.courtShortName, style: t.textTheme.bodyMedium?.copyWith(color: _soft)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: l.notifications,
                        onPressed: () => context.push('/notifications'),
                        icon: Badge(
                          isLabelVisible: unread > 0,
                          label: Text('$unread'),
                          child: const Icon(AppIcons.notifications, color: Colors.white, size: 28),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: l.profile,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push('/profile'),
                          child: AvatarInitials(name: name, size: 76, onDark: true),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.welcome(name),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.textTheme.headlineSmall?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppColors.gold, width: 1.2),
                              ),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: '${l.advocateCode} : '),
                                    TextSpan(
                                      text: code ?? '-',
                                      style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                                style: t.textTheme.titleSmall?.copyWith(
                                  color: AppColors.goldSoft,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                const Icon(AppIcons.calendar, size: 16, color: _soft),
                                const SizedBox(width: 8),
                                Text(
                                  Fmt.displayDate(today, locale: context.localeName),
                                  style: t.textTheme.bodyMedium?.copyWith(color: _soft),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Justice for All" brand banner.
class _JusticeBanner extends StatelessWidget {
  const _JusticeBanner();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = Theme.of(context);
    return Container(
      height: 96,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.tokens.featureBorder),
        gradient: LinearGradient(
          colors: Theme.of(context).brightness == Brightness.light
              ? const [AppColors.navyDeep, AppColors.navy, AppColors.navyLight]
              : [context.tokens.featureBottom, context.tokens.featureTop],
        ),
      ),
      child: Stack(
        children: [
          // Gold-toned courthouse photo fading in from the right.
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 170,
            child: ExcludeSemantics(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => const LinearGradient(
                  colors: [Colors.transparent, Color(0xCCFFFFFF), Colors.white],
                  stops: [0, .45, 1],
                ).createShader(r),
                child: Image.asset('assets/images/court_banner.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg + 4),
            child: Row(
              children: [
                const BrandMark(size: 56, shadow: false),
                Container(
                  width: 1,
                  height: 48,
                  margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  color: AppColors.gold.withValues(alpha: .6),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.justiceForAll, style: t.textTheme.titleMedium?.copyWith(color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(
                        l.justiceForAllSubtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.textTheme.bodySmall?.copyWith(color: _soft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 90),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
