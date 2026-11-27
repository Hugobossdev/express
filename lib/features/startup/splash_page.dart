import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/state/session_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';

/// EX-01 Démarrage
///
/// One brand moment, played once: the plate arrives, its rim is drawn in
/// coral, three sides land on the rim (a meal being composed), then the name
/// and the promise settle underneath. About 1.3 s on a first launch; a
/// returning customer goes straight in once the session is read.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  Timer? _timer;
  Timer? _slowStart;

  /// How long the brand moment plays on a first launch.
  static const _brandMoment = Duration(milliseconds: 1600);

  /// True only while the stored session is still being read after the
  /// brand moment: the progress bar never shows on a normal start.
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    _slowStart = Timer(_brandMoment, () {
      if (mounted) setState(() => _waiting = true);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Reduce motion": the finished composition, without the choreography.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  /// Leaves as soon as the stored session is read (bounded, so a slow
  /// network never traps the customer here). Only a first launch waits for
  /// the brand moment to finish; a returning customer goes straight in (HIG:
  /// a launch screen is not a branding opportunity).
  Future<void> _leave() async {
    final session = context.read<SessionController>();
    final clock = Stopwatch()..start();
    // A cancellable bound (not Future.timeout) so leaving early leaves no
    // timer running.
    final read = Completer<void>();
    void done() => read.isCompleted ? null : read.complete();
    _timer = Timer(const Duration(seconds: 6), done);
    session.startup.then((_) => done(), onError: (_) => done());
    await read.future;
    _timer?.cancel();
    if (!mounted) return;
    if (!session.onboardingDone) {
      final rest = _brandMoment - clock.elapsed;
      if (rest > Duration.zero) {
        final played = Completer<void>();
        _timer = Timer(rest, played.complete);
        await played.future;
        if (!mounted) return;
      }
    }
    context.go(session.onboardingDone ? AppRoutes.home : AppRoutes.onboarding);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _slowStart?.cancel();
    _c.dispose();
    super.dispose();
  }

  /// Fades a block in while it rises a few pixels, inside [from]..[to].
  Widget _rise({
    required double from,
    required double to,
    required Widget child,
  }) {
    final a = _c.drive(
      CurveTween(curve: Interval(from, to, curve: Curves.easeOutCubic)),
    );
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.35),
          end: Offset.zero,
        ).animate(a),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: SafeArea(
      child: Stack(
        children: [
          Center(
            // Scales down as one piece on very small or landscape screens.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(child: _PlateStage(animation: _c)),
                    const SizedBox(height: AppSpacing.l + 4),
                    _rise(
                      from: 0.42,
                      to: 0.80,
                      child: const BrandLogo(size: 56, showTagline: false),
                    ),
                    const SizedBox(height: AppSpacing.m - 2),
                    _rise(
                      from: 0.58,
                      to: 0.96,
                      child: Text(
                        'Ta cuisine, ta recette, livrée.',
                        style: Theme.of(context).textTheme.bodyLarge
                            ?.copyWith(color: AppColors.secondaryText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_waiting)
            const Positioned(
              left: 0,
              right: 0,
              bottom: AppSpacing.xl,
              child: Center(
                child: SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: AppColors.border,
                    color: AppColors.primary,
                    semanticsLabel: 'Ouverture de Miadounou Express',
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The plate, its coral rim and the three sides landing on it.
class _PlateStage extends StatelessWidget {
  const _PlateStage({required this.animation});
  final Animation<double> animation;

  static const double _size = 264;
  static const double _rimRadius = 104;
  static const double _plate = 150;
  static const double _side = 54;

  /// Where each side lands on the rim (degrees, 0 = right, clockwise).
  static const List<(String, double)> _sides = [
    (AppImages.plantain, -138),
    (AppImages.skewers, -24),
    (AppImages.juice, 96),
  ];

  Animation<double> _part(double from, double to, Curve curve) =>
      animation.drive(CurveTween(curve: Interval(from, to, curve: curve)));

  @override
  Widget build(BuildContext context) {
    final plateIn = _part(0, 0.42, Curves.easeOutCubic);
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RimPainter(
                progress: _part(0.10, 0.78, Curves.easeInOutCubic),
                radius: _rimRadius,
              ),
            ),
          ),
          FadeTransition(
            opacity: plateIn,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.82, end: 1).animate(plateIn),
              child: const _Disc(asset: AppImages.jollof, size: _plate, rim: 6),
            ),
          ),
          for (var i = 0; i < _sides.length; i++)
            Align(
              alignment: Alignment(
                math.cos(_sides[i].$2 * math.pi / 180) *
                    _rimRadius /
                    ((_size - _side) / 2),
                math.sin(_sides[i].$2 * math.pi / 180) *
                    _rimRadius /
                    ((_size - _side) / 2),
              ),
              child: ScaleTransition(
                scale: _part(
                  0.32 + i * 0.11,
                  0.62 + i * 0.11,
                  Curves.easeOutBack,
                ),
                child: _Disc(asset: _sides[i].$1, size: _side, rim: 4),
              ),
            ),
        ],
      ),
    );
  }
}

/// A round photo on a white rim, like a plate seen from above.
class _Disc extends StatelessWidget {
  const _Disc({required this.asset, required this.size, required this.rim});
  final String asset;
  final double size;
  final double rim;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(rim),
    decoration: BoxDecoration(
      color: AppColors.white,
      shape: BoxShape.circle,
      boxShadow: AppShadows.raised,
    ),
    child: FoodImage(
      asset: asset,
      width: size - rim * 2,
      height: size - rim * 2,
      radius: size,
    ),
  );
}

/// A faint full circle, then the coral rim drawn clockwise from the top.
class _RimPainter extends CustomPainter {
  _RimPainter({required this.progress, required this.radius})
    : super(repaint: progress);
  final Animation<double> progress;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final t = progress.value;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.border.withValues(alpha: t.clamp(0.0, 1.0)),
    );
    if (t <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * t,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.progress != progress || old.radius != radius;
}
