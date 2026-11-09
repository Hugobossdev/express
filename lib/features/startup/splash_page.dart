import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../theme.dart';

/// EX-01 Démarrage
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1400), _leave);
  }

  /// Leaves once the brand moment played and the stored session was read
  /// back (bounded, so a slow network never traps the customer here).
  Future<void> _leave() async {
    final session = context.read<SessionController>();
    await session.startup.timeout(const Duration(seconds: 6), onTimeout: () {});
    if (!mounted) return;
    context.go(session.onboardingDone ? AppRoutes.home : AppRoutes.onboarding);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Center(
      child: FadeTransition(
        opacity: _c,
        child: ScaleTransition(
          scale: Tween<double>(
            begin: 0.92,
            end: 1,
          ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandLogo(size: 76, showTagline: false),
              const SizedBox(height: AppSpacing.l),
              Text(
                'Ta cuisine, ta recette, livrée.',
                style: Theme.of(context).textTheme.bodyLarge
                    ?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SizedBox(
                width: 120,
                child: LinearProgressIndicator(
                  minHeight: 5,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const DemoDataBadge(label: 'Version de démonstration'),
            ],
          ),
        ),
      ),
    ),
  );
}
