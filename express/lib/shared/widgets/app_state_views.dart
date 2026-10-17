import 'package:flutter/material.dart';

import '../../core/config/app_environment.dart';
import '../../theme.dart';

/// Reusable skeleton block with a soft shimmer-like pulse.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox(
      {super.key, this.width, this.height = 16, this.radius = 12});
  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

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
            color:
                Color.lerp(AppColors.surfaceSoft, AppColors.border, _c.value),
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
  Widget build(BuildContext context) => Column(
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
                  const SkeletonBox(
                      width: 84, height: 84, radius: AppRadius.md),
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
        AppStateTone.neutral => AppColors.secondaryText,
        AppStateTone.danger => AppColors.danger,
        AppStateTone.success => AppColors.success,
      };

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.l),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                    color: AppColors.surfaceSoft, shape: BoxShape.circle),
                child: Icon(icon, size: 34, color: _color),
              ),
              const SizedBox(height: AppSpacing.m),
              Text(title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpacing.s),
              Text(message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.secondaryText)),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.l),
                SizedBox(
                  width: 220,
                  child: ElevatedButton(
                      onPressed: onAction, child: Text(actionLabel!)),
                ),
              ],
            ],
          ),
        ),
      );
}

enum AppStateTone { neutral, danger, success }

/// Small "Données de démonstration" pill.
class DemoDataBadge extends StatelessWidget {
  const DemoDataBadge(
      {super.key,
      this.label = 'Données de démonstration',
      this.compact = false});
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final normalized = label.toLowerCase();
    final isDemoLabel = normalized.contains('démonstr') ||
        normalized.contains('demo') ||
        normalized.contains('simulation') ||
        normalized.contains('simulé') ||
        normalized.contains('démo');
    if (!AppEnvironment.useDemoData && isDemoLabel) {
      return const SizedBox.shrink();
    }
    return Container(
        padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 12, vertical: compact ? 4 : 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.science_outlined,
                size: compact ? 12 : 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w800,
                    fontSize: compact ? 10 : 11,
                  ),
            ),
          ],
        ),
      );
  }
}

class CatalogDataBadge extends StatelessWidget {
  const CatalogDataBadge({super.key});

  @override
  Widget build(BuildContext context) => DemoDataBadge(
        label: AppEnvironment.useDemoData
            ? 'Catalogue de démonstration'
            : 'Catalogue connecté au backend',
      );
}

/// Inline informational / warning banner.
class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    required this.message,
    this.icon = Icons.info_outline,
    this.tone = AppNoticeTone.info,
    this.title,
  });

  final String message;
  final String? title;
  final IconData icon;
  final AppNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      AppNoticeTone.info => AppColors.primary,
      AppNoticeTone.warning => AppColors.warning,
      AppNoticeTone.danger => AppColors.danger,
      AppNoticeTone.success => AppColors.success,
    };
    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.s + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(title!,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: color, fontWeight: FontWeight.w800)),
                if (title != null) const SizedBox(height: 2),
                Text(message,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: AppColors.text, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum AppNoticeTone { info, warning, danger, success }
