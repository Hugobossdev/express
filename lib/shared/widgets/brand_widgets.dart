import 'package:flutter/material.dart';

import '../../theme.dart';

/// MIADOUNOU EXPRESS wordmark with the coral spark glyph.
class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 44,
    this.showTagline = true,
    this.compact = false,
  });
  final double size;
  final bool showTagline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(size * 0.32),
          ),
          child: Icon(
            Icons.local_fire_department,
            color: Colors.white,
            size: size * 0.56,
          ),
        ),
        SizedBox(width: compact ? 8 : 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MIADOUNOU',
              style: t.titleMedium?.copyWith(
                fontSize: compact ? 14 : 17,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
                height: 1.05,
              ),
            ),
            Row(
              children: [
                Text(
                  'EXPRESS',
                  style: t.labelMedium?.copyWith(
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                    // Small text: the dark coral passes WCAG 4.5:1 on cream.
                    color: AppColors.action,
                    height: 1.1,
                  ),
                ),
              ],
            ),
            if (showTagline)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Plats cuisinés et livrés',
                  style: t.bodySmall?.copyWith(
                    fontSize: 12,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Fixed bottom action bar used in checkout / builder flows.
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.white,
      border: const Border(top: BorderSide(color: AppColors.border)),
      boxShadow: AppShadows.raised,
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: padding ?? const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: child,
      ),
    ),
  );
}

/// Simple numbered step indicator.
class StepProgressBar extends StatelessWidget {
  const StepProgressBar({
    super.key,
    required this.current,
    required this.total,
    this.labels,
  });
  final int current;
  final int total;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: List.generate(total, (i) {
          final done = i <= current;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i == total - 1 ? 0 : 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                height: 6,
                decoration: BoxDecoration(
                  color: done ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          );
        }),
      ),
      if (labels != null && current < labels!.length)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Étape ${current + 1}/$total · ${labels![current]}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.secondaryText,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
    ],
  );
}

/// Row with a label on the left and value on the right (totals, summaries).
class SummaryRow extends StatelessWidget {
  const SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasize = false,
    this.valueColor,
  });
  final String label;
  final String value;
  final bool emphasize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: emphasize
                  ? t.titleMedium?.copyWith(fontWeight: FontWeight.w600)
                  : t.bodyMedium?.copyWith(color: AppColors.secondaryText),
            ),
          ),
          Text(
            value,
            style: emphasize
                ? t.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: valueColor,
                  )
                : t.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? AppColors.text,
                  ),
          ),
        ],
      ),
    );
  }
}

/// Generic tappable settings/menu row.
class AppMenuTile extends StatelessWidget {
  const AppMenuTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.iconColor,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color? iconColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                // Quiet by default; a caller's colour (e.g. danger) keeps its tint.
                decoration: BoxDecoration(
                  color: iconColor?.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: iconColor ?? AppColors.secondaryText,
                ),
              ),
              const SizedBox(width: AppSpacing.m - 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall?.copyWith(fontSize: 14),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              badge!,
                              style: t.labelSmall?.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              trailing ??
                  const Icon(
                    Icons.chevron_right,
                    color: AppColors.secondaryText,
                    size: 22,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// White rounded card container used everywhere.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
  });
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding ?? const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: color ?? AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Keeps the phone-first layout at a readable width on tablets and the web:
/// beyond [maxWidth] the app is centred on the background colour, and the
/// MediaQuery size reports the narrowed width so layouts adapt to it.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = 760});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: AppColors.background,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          child: MediaQuery(
            data: media.copyWith(size: Size(maxWidth, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}
