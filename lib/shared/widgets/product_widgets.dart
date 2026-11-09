import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:provider/provider.dart';

import '../../core/state/catalog_controller.dart';
import 'data_notices.dart';

import 'package:flutter/material.dart';

import '../../core/models/catalog_models.dart';
import '../../core/utils/formatters.dart';
import '../../theme.dart';

/// Rounded image with graceful fallback when the asset is missing.
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.radius = AppRadius.md,
    this.fit = BoxFit.cover,
  });

  final String asset;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  Widget _placeholder() => Container(
    width: width,
    height: height,
    color: AppColors.surfaceSoft,
    child: const Icon(Icons.restaurant_menu, color: AppColors.secondaryText),
  );

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(asset);
    final remote =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: asset.isEmpty
          ? _placeholder()
          : remote
          ? Image.network(
              asset,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, _, _) => _placeholder(),
            )
          : Image.asset(
              asset,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, _, _) => _placeholder(),
            ),
    );
  }
}

class ProductBadgeChip extends StatelessWidget {
  const ProductBadgeChip({super.key, required this.badge});
  final ProductBadge badge;

  @override
  Widget build(BuildContext context) {
    if (badge == ProductBadge.none) return const SizedBox.shrink();
    final (label, color) = switch (badge) {
      ProductBadge.populaire => ('Populaire', AppColors.action),
      ProductBadge.nouveau => ('Nouveau', AppColors.success),
      ProductBadge.bestSeller => ('Best-seller', AppColors.ink),
      ProductBadge.promo => ('Offre', AppColors.warning),
      ProductBadge.none => ('', AppColors.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}

/// Horizontal product card used in list sections.
class ProductListCard extends StatelessWidget {
  const ProductListCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onAdd,
  });
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  FoodImage(asset: product.imageAsset, width: 96, height: 96),
                  if (!product.available)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.text.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Épuisé',
                          style: t.labelSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall?.copyWith(
                              fontSize: 15,
                              height: 1.25,
                            ),
                          ),
                        ),
                        if (product.badge != ProductBadge.none) ...[
                          const SizedBox(width: AppSpacing.s),
                          ProductBadgeChip(badge: product.badge),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    ProvenanceNotice(
                      provenance: product.provenance,
                      compact: true,
                    ),
                    Text(
                      product.shortDescription,
                      maxLines: 1,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 13,
                          color: AppColors.secondaryText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${product.prepMinutes} min',
                          style: t.labelSmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        if (product.configurable) ...[
                          const SizedBox(width: 10),
                          Icon(Icons.tune, size: 13, color: AppColors.action),
                          const SizedBox(width: 4),
                          Text(
                            'Composable',
                            style: t.labelSmall?.copyWith(
                              color: AppColors.action,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.configurable
                                ? 'dès ${Formatters.price(product.basePrice)}'
                                : Formatters.price(product.basePrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        AddButton(
                          onPressed:
                              (product.available &&
                                  (context
                                          .watch<CatalogController?>()
                                          ?.canOrder ??
                                      true))
                              ? onAdd
                              : null,
                        ),
                      ],
                    ),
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

/// Vertical card used in horizontal carousels.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    required this.onAdd,
  });
  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      width: 184,
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    FoodImage(
                      asset: product.imageAsset,
                      width: double.infinity,
                      height: 112,
                    ),
                    if (product.badge != ProductBadge.none)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: ProductBadgeChip(badge: product.badge),
                      ),
                    if (!product.available)
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.text.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Épuisé',
                            style: t.labelMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.s + 2),
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.titleSmall?.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                ProvenanceNotice(provenance: product.provenance, compact: true),
                Text(
                  product.shortDescription,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
                ),
                const SizedBox(height: AppSpacing.s + 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        product.configurable
                            ? 'dès ${Formatters.price(product.basePrice)}'
                            : Formatters.price(product.basePrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    AddButton(
                      onPressed:
                          (product.available &&
                              (context.watch<CatalogController?>()?.canOrder ??
                                  true))
                          ? onAdd
                          : null,
                      size: 34,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onPressed, this.size = 38});
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Material(
    color: onPressed == null ? AppColors.border : AccessibleActions.action,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onPressed,
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(Icons.add, color: Colors.white, size: size * 0.55),
      ),
    ),
  );
}

/// Section header with optional "Voir tout" action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.subtitle,
  });
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontSize: 19),
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.secondaryText),
                ),
              ),
          ],
        ),
      ),
      if (actionLabel != null && onAction != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

class CategoryBubble extends StatelessWidget {
  const CategoryBubble({
    super.key,
    required this.category,
    required this.onTap,
    this.selected = false,
  });
  final Category category;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                category.imageAsset,
                width: 62,
                height: 62,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 62,
                  height: 62,
                  color: AppColors.surfaceSoft,
                  child: const Icon(
                    Icons.lunch_dining,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            category.name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: selected ? AppColors.action : AppColors.text,
              height: 1.2,
            ),
          ),
        ],
      ),
    ),
  );
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 20,
  });
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  // Removal is a separate, explicit action: the decrease control stops at
  // [min] instead of silently deleting the line.

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepIcon(
          icon: Icons.remove,
          label: 'Diminuer la quantité',
          onTap: value <= min ? null : () => onChanged(value - 1),
        ),
        SizedBox(
          width: 34,
          child: Text(
            '$value',
            semanticsLabel: 'Quantité : $value',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        _StepIcon(
          icon: Icons.add,
          label: 'Augmenter la quantité',
          onTap: value >= max ? null : () => onChanged(value + 1),
        ),
      ],
    ),
  );
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        customBorder: const CircleBorder(),
        radius: 22,
        // Cible tactile de 44 px ; seul le disque visuel reste à 32 px.
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 17,
                color: onTap == null ? AppColors.border : AppColors.text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
