import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/widgets/widgets.dart';
import '../../theme/app_theme.dart';
import 'session_controller.dart';

/// Logo size: the same 128 px the Android launch screen uses (android/.../launch_logo.png).
const _mark = 128.0;

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tk = context.tokens;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [tk.heroTop, tk.heroBottom],
            ),
          ),
          // The logo sits exactly in the centre of the screen at 128 px, where Android's launch screen
          // draws it, and appears on the first frame, so the launch screen and this one read as one.
          child: LayoutBuilder(
            builder: (context, c) {
              final top = (c.maxHeight - _mark) / 2;
              return Stack(
                children: [
                  Positioned(top: top, left: 0, right: 0, child: const Center(child: BrandMark(size: _mark))),
                  Positioned(
                    top: top + _mark + AppSpacing.xl,
                    left: AppSpacing.xl,
                    right: AppSpacing.xl,
                    child: Column(
                      children: [
                        FadeSlideIn(
                          order: 1,
                          child: Text(
                            context.l10n.appName,
                            style: t.textTheme.headlineMedium?.copyWith(color: Colors.white, letterSpacing: .2),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        FadeSlideIn(
                          order: 2,
                          child: Text(
                            context.l10n.appTagline,
                            textAlign: TextAlign.center,
                            style: t.textTheme.bodyMedium?.copyWith(color: const Color(0xFFC9D2E0)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 56 + MediaQuery.paddingOf(context).bottom,
                    child: Center(
                      child: SizedBox(
                        width: 112,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            minHeight: 3,
                            color: AppColors.gold,
                            backgroundColor: Colors.white.withValues(alpha: .12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
