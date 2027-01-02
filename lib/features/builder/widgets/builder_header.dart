import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// Segmented progress built from the controller's real steps: done
/// segments are links back, the caption names the next step.
class BuilderProgress extends StatelessWidget {
  const BuilderProgress({super.key});

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final labels = b.stepLabels;
    final current = b.stepIndex;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  button: i < current,
                  label: i < current
                      ? 'Revenir à l’étape ${labels[i]}'
                      : 'Étape ${i + 1} : ${labels[i]}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: i < current ? () => b.goTo(i) : null,
                    // 48 dp tall hit area around a thin bar.
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      padding: EdgeInsets.only(
                        right: i == labels.length - 1 ? 0 : 4,
                      ),
                      child: AnimatedContainer(
                        duration: reduce ? Duration.zero : AppMotion.base,
                        curve: AppMotion.enter,
                        height: i == current ? 6 : 4,
                        decoration: BoxDecoration(
                          color: i < current
                              ? AppColors.primaryDeep
                              : i == current
                              ? AppColors.primary
                              : AppColors.border,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Étape ${current + 1} sur ${labels.length}',
                  style: t.labelMedium?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            if (current + 1 < labels.length)
              Expanded(
                child: Text(
                  'Ensuite : ${labels[current + 1]}',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.labelMedium?.copyWith(
                    color: AppColors.secondaryText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Opening of the first step: the dish's own photo, name, description and
/// starting price. Kept short so the first choices show without scrolling.
class ProductHero extends StatelessWidget {
  const ProductHero({super.key, this.photo = true});

  /// False when the plate being composed is already drawn above.
  final bool photo;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final p = b.product;
    final t = Theme.of(context).textTheme;
    final screen = MediaQuery.sizeOf(context);
    final photo = this.photo && p.imageAsset.isNotEmpty;
    final meta = <Widget>[
      _Meta(
        icon: Icons.sell_outlined,
        label: 'Dès ${Formatters.price(b.basePrice)}',
      ),
      if (b.prepMinutes > 0)
        _Meta(icon: Icons.schedule, label: '${b.prepMinutes} min'),
      if (p.portion != null && p.portion!.isNotEmpty)
        _Meta(icon: Icons.restaurant, label: p.portion!),
    ];
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (b.original != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                const Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: AppColors.action,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Tu modifies l’article de ton panier',
                    style: t.labelMedium?.copyWith(color: AppColors.action),
                  ),
                ),
              ],
            ),
          ),
        Text(p.name, style: t.headlineSmall?.copyWith(fontSize: 24)),
        if (p.shortDescription.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            p.shortDescription,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodyMedium?.copyWith(color: AppColors.secondaryText),
          ),
        ],
        const SizedBox(height: AppSpacing.s),
        Wrap(spacing: 12, runSpacing: 6, children: meta),
      ],
    );
    if (!photo) return text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          // Large enough to make the dish appetising, small enough that the
          // first choices start above the fold on a 640 px phone.
          height: (screen.height * 0.22).clamp(120.0, 210.0),
          child: Stack(
            fit: StackFit.expand,
            children: [
              FoodImage(asset: p.imageAsset, radius: AppRadius.lg),
              if (p.badge != ProductBadge.none)
                Positioned(
                  left: 12,
                  top: 12,
                  child: ProductBadgeChip(badge: p.badge),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        text,
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: AppColors.primaryDeep),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: AppColors.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}
