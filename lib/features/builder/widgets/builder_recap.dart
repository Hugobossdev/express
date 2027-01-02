import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// Index of the step that holds [groupId], or null if it is hidden.
int? stepOfGroup(FoodBuilderController b, String groupId) {
  for (final s in b.steps) {
    if (s.groups.any((g) => g.id == groupId)) return s.index;
  }
  return null;
}

/// The composition as it will reach the cart: same getters as
/// `buildCartItem` (selectedModifiers, selectedRemovals, prices), nothing
/// recomputed here. [onEdit] adds a « Modifier » link per group.
class CompositionDetails extends StatelessWidget {
  const CompositionDetails({
    super.key,
    this.onEdit,
    this.showInstructions = true,
  });
  final ValueChanged<int>? onEdit;
  final bool showInstructions;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final mods = b.selectedModifiers;
    final muted = t.labelMedium?.copyWith(color: AppColors.secondaryText);
    final tabular = const [FontFeature.tabularFigures()];
    // Large text wraps the amount instead of pushing it off the screen.
    Widget amount(String value, TextStyle? style) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
      child: Text(
        value,
        textAlign: TextAlign.end,
        style: style?.copyWith(fontFeatures: tabular),
      ),
    );
    Widget line(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: strong ? t.titleSmall : t.bodyMedium),
          ),
          const SizedBox(width: AppSpacing.s),
          amount(value, strong ? t.titleSmall : t.bodyMedium),
        ],
      ),
    );
    Widget heading(String title, {int? step}) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s + 4, bottom: 2),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: muted),
          if (onEdit != null && step != null)
            Semantics(
              button: true,
              label: 'Modifier $title',
              excludeSemantics: true,
              child: TextButton(
                onPressed: () => onEdit!(step),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text('Modifier'),
              ),
            ),
        ],
      ),
    );

    final groups = <Widget>[];
    for (final g in b.product.modifierGroups) {
      final step = stepOfGroup(b, g.id);
      if (step == null) continue;
      final picked = mods.where((m) => m.groupId == g.id).toList();
      if (picked.isEmpty && g.min == 0) continue;
      groups
        ..add(heading(g.title, step: step))
        ..addAll(
          picked.isEmpty
              ? [
                  Text(
                    'À compléter',
                    style: t.bodyMedium?.copyWith(color: AppColors.danger),
                  ),
                ]
              : picked.map(
                  (m) => line(
                    modifierLabel(m),
                    Formatters.priceDelta(m.lineDelta),
                  ),
                ),
        );
    }
    final prefs = [
      if (b.genericSpiceAllowed) 'Piment : ${b.spiceLevel}',
      if (b.genericPreferencesAllowed) ...b.preferences,
    ];
    final note = b.instructions.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (b.product.imageAsset.isNotEmpty) ...[
              FoodImage(
                asset: b.product.imageAsset,
                width: 52,
                height: 52,
                radius: AppRadius.sm,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.product.name, style: t.titleMedium),
                  if (b.variant != null)
                    Text(
                      b.variant!.label,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    )
                  else if (!b.variantSatisfied)
                    Text(
                      'Variante à choisir',
                      style: t.bodySmall?.copyWith(color: AppColors.danger),
                    ),
                ],
              ),
            ),
            amount(Formatters.price(b.basePrice), t.titleSmall),
          ],
        ),
        ...groups,
        if (b.servings.isNotEmpty) ...[
          heading('Dans chaque assiette'),
          Text(b.servings.map((s) => s.text).join(' · '), style: t.bodyMedium),
        ],
        if (b.selectedRemovals.isNotEmpty) ...[
          heading('Retiré'),
          for (final r in b.selectedRemovals)
            line('Sans ${r.label}', 'Gratuit'),
        ],
        if (prefs.isNotEmpty) ...[
          heading('Préférences'),
          Text(prefs.join(' · '), style: t.bodyMedium),
        ],
        if (showInstructions && note.isNotEmpty) ...[
          heading('Instructions'),
          Text('« $note »', style: t.bodyMedium),
        ],
        const Divider(height: AppSpacing.l),
        line('Prix de base', Formatters.price(b.basePrice)),
        if (b.modifiersTotal != 0)
          line('Suppléments', Formatters.priceDelta(b.modifiersTotal)),
        line('Prix unitaire', Formatters.price(b.unitPrice)),
        if (b.quantity > 1) line('Quantité', '× ${b.quantity}'),
        line('Total', Formatters.price(b.totalPrice), strong: true),
        const SizedBox(height: 4),
        Text(
          'Prix indicatif : la cuisine confirme le prix et la disponibilité avant la commande.',
          style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
        ),
      ],
    );
  }
}

/// Opens the full composition over the current step; « Modifier » closes
/// it and jumps to that step, every other choice kept.
Future<void> showCompositionSheet(BuildContext context) {
  final b = context.read<FoodBuilderController>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      maxWidth: 640,
    ),
    builder: (sheet) => ChangeNotifierProvider.value(
      value: b,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          0,
          AppSpacing.m,
          AppSpacing.l,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Ta composition',
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            CompositionDetails(
              onEdit: (step) {
                Navigator.of(sheet).pop();
                b.goTo(step);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Compact line above the choices of the middle steps: what is already in
/// the meal, with the photos the catalog has for it. Opens the full sheet.
class CompositionStrip extends StatelessWidget {
  const CompositionStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final labels = b.selectedModifiers.map(modifierLabel).toList();
    final photos = [
      for (final g in b.product.modifierGroups)
        for (final o in g.options)
          if (o.imageAsset != null && b.isSelected(g.id, o.id)) o.imageAsset!,
    ].take(4).toList();
    return Semantics(
      button: true,
      label: 'Voir ma composition',
      value: labels.isEmpty ? 'Recette de base' : labels.join(', '),
      excludeSemantics: true,
      onTap: () => showCompositionSheet(context),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          onTap: () => showCompositionSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
            child: Row(
              children: [
                SizedBox(
                  width: 36.0 + (photos.isEmpty ? 0 : (photos.length) * 18),
                  height: 36,
                  child: Stack(
                    children: [
                      _Thumb(asset: b.product.imageAsset),
                      for (final (i, p) in photos.indexed)
                        Positioned(
                          left: (i + 1) * 18.0,
                          child: _Thumb(asset: p),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge?.copyWith(fontSize: 14),
                      ),
                      Text(
                        labels.isEmpty ? 'Recette de base' : labels.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelSmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_less, color: AppColors.primaryDeep),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.asset});
  final String asset;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    padding: const EdgeInsets.all(2),
    decoration: const BoxDecoration(
      color: AppColors.white,
      shape: BoxShape.circle,
    ),
    child: FoodImage(asset: asset, width: 32, height: 32, radius: 16),
  );
}
