import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Reusable skeleton block with a soft shimmer-like pulse.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.radius = 12,
  });
  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "reduce motion" setting: a still placeholder.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: Color.lerp(AppColors.surfaceSoft, AppColors.border, _c.value),
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    ),
  );
}

/// Skeleton list used by catalog screens while loading.
class CatalogSkeleton extends StatelessWidget {
  const CatalogSkeleton({super.key, this.itemCount = 4});
  final int itemCount;

  @override
  // A placeholder never overflows: in a short space the extra cards are
  // clipped; inside a list it keeps its natural height.
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: const NeverScrollableScrollPhysics(),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        itemCount,
        (i) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.m),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.m),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const SkeletonBox(width: 84, height: 84, radius: AppRadius.md),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      SkeletonBox(width: 150, height: 14),
                      SizedBox(height: AppSpacing.s),
                      SkeletonBox(width: 110, height: 12),
                      SizedBox(height: AppSpacing.m),
                      SkeletonBox(width: 80, height: 16),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Generic empty / error / offline placeholder.
class AppStateMessage extends StatelessWidget {
  const AppStateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.tone = AppStateTone.neutral,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final AppStateTone tone;

  Color get _color => switch (tone) {
    // Brand orange on the peach disc (3.2:1), as the category glyphs.
    AppStateTone.neutral => AppColors.primaryDeep,
    AppStateTone.danger => AppColors.danger,
    AppStateTone.success => AppColors.success,
  };

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.l),
      // Empty, error and offline states arrive gently instead of snapping in.
      child: EntranceGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EntranceItem(
              index: 0,
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.white, AppColors.surfaceSoft],
                  ),
                  boxShadow: AppShadows.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: _color),
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            EntranceItem(
              index: 1,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            EntranceItem(
              index: 2,
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.secondaryText),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.l),
              EntranceItem(
                index: 3,
                // At least 220 wide, wider for a long label rather than
                // wrapping it onto two lines.
                child: ElevatedButton(
                  onPressed: onAction,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(220, 54),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.l,
                    ),
                  ),
                  child: Text(actionLabel!, textAlign: TextAlign.center),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

enum AppStateTone { neutral, danger, success }

/// Inline informational / warning banner.
class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.tone = AppNoticeTone.info,
    this.title,
    this.foregroundColor,
  });

  final String message;
  final String? title;
  final IconData icon;
  final AppNoticeTone tone;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      AppNoticeTone.info => AppColors.ink,
      AppNoticeTone.warning => AppColors.warning,
      AppNoticeTone.danger => AppColors.danger,
      AppNoticeTone.success => AppColors.success,
    };
    // Information sits on the warm cream surface; warnings and errors keep
    // a tint of their own colour.
    final info = tone == AppNoticeTone.info;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: info ? AppColors.surfaceSoft : color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: info
              ? AppColors.primary.withValues(alpha: 0.14)
              : color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: foregroundColor ?? color),
          const SizedBox(width: AppSpacing.s + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title!,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: foregroundColor ?? color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                if (title != null) const SizedBox(height: 2),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.text, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum AppNoticeTone { info, warning, danger, success }
