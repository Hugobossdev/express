import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// Everything an option widget needs to draw itself, read once from the
/// controller so the cards, rows and chips stay pure presentation.
class OptionState {
  OptionState(FoodBuilderController b, this.group, this.option)
    : selected = b.isSelected(group.id, option.id),
      issue = b.selectedIssue(group, option),
      reason = b.blockedReason(group, option),
      quantity = b.isSelected(group.id, option.id)
          ? b.quantityOf(option.id)
          : 0,
      canIncrement = b.canIncrement(group, option),
      advice = b.adviceFor(group, option),
      submitting = b.submitting;

  final ModifierGroup group;
  final ModifierOption option;
  final bool selected, canIncrement, submitting;
  final String? issue, reason;

  /// The kitchen's own pairing with a choice already made.
  final String? advice;
  final int quantity;

  bool get single => group.selection == ModifierSelection.single;
  bool get disabled => submitting || reason != null;
  bool get unavailable => !option.available;

  /// Line shown under the label: why it cannot be picked, or what is wrong
  /// with a restored choice.
  String? get problem => issue ?? (disabled ? reason : null);

  /// What one plate gets, said before choosing.
  String? get portion {
    if (option.portionPercent != 100) {
      final change = option.portionPercent - 100;
      return 'Base ${change > 0 ? '+' : '−'} ${change.abs()} %';
    }
    if (option.servings.isEmpty) return null;
    return option.servings.length == 1
        ? '${option.servings.single.quantity} ${option.servings.single.unit}'
        : option.servings.map((s) => s.text).join(' + ');
  }

  /// "Inclus" when free, the supplement otherwise; for an option taken
  /// several times, the amount it adds to the meal.
  String get priceLabel =>
      Formatters.priceDelta(option.priceDelta * (quantity > 1 ? quantity : 1));
}

void _toggle(BuildContext context, OptionState s) {
  HapticFeedback.selectionClick();
  context.read<FoodBuilderController>().toggle(s.group, s.option);
}

Duration _d(BuildContext context, Duration d) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

TextStyle? _priceStyle(BuildContext context, OptionState s) =>
    Theme.of(context).textTheme.labelMedium?.copyWith(
      color: s.option.priceDelta == 0 ? AppColors.success : AppColors.text,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// Selected / unselected mark: a radio for one choice, a tick for several.
class _Mark extends StatelessWidget {
  const _Mark({required this.selected, required this.single});
  final bool selected, single;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: _d(context, AppMotion.fast),
    width: 24,
    height: 24,
    decoration: BoxDecoration(
      shape: single ? BoxShape.circle : BoxShape.rectangle,
      borderRadius: single ? null : BorderRadius.circular(6),
      color: selected ? AppColors.primaryDeep : AppColors.white,
      border: Border.all(
        color: selected ? AppColors.primaryDeep : AppColors.secondaryText,
        width: 1.6,
      ),
    ),
    child: selected
        ? const PopIn(child: Icon(Icons.check, size: 16, color: Colors.white))
        : null,
  );
}

class _Meta extends StatelessWidget {
  const _Meta(this.s);
  final OptionState s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final problem = s.problem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (s.portion case final portion?)
          Text(
            portion,
            style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
          ),
        if (s.advice case final advice?)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              advice,
              style: t.labelSmall?.copyWith(color: AppColors.action),
            ),
          ),
        if (s.option.allergens.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 14,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Contient : ${s.option.allergens.join(', ')}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.labelSmall?.copyWith(color: AppColors.warning),
                  ),
                ),
              ],
            ),
          ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              problem,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(
                color: s.issue != null || s.unavailable
                    ? AppColors.danger
                    : AppColors.secondaryText,
              ),
            ),
          ),
      ],
    );
  }
}

BoxDecoration _frame(OptionState s) => BoxDecoration(
  color: s.selected ? AppColors.surfaceSoft : AppColors.white,
  borderRadius: BorderRadius.circular(AppRadius.md),
  border: Border.all(
    color: s.issue != null
        ? AppColors.danger
        : s.selected
        ? AppColors.primaryDeep
        : AppColors.border,
    width: s.selected || s.issue != null ? 1.6 : 1,
  ),
);

/// Visual card for groups whose options carry a photo (bases, proteins):
/// the photo leads, the tick sits on it, the supplement reads below.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.group, required this.option});
  final ModifierGroup group;
  final ModifierOption option;

  @override
  Widget build(BuildContext context) {
    final s = OptionState(
      context.watch<FoodBuilderController>(),
      group,
      option,
    );
    final t = Theme.of(context).textTheme;
    return Semantics(
      inMutuallyExclusiveGroup: s.single,
      checked: s.selected,
      enabled: !s.disabled,
      child: PressableScale(
        enabled: !s.disabled,
        child: Opacity(
          opacity: s.disabled && !s.selected ? 0.55 : 1,
          child: AnimatedContainer(
            duration: _d(context, AppMotion.fast),
            decoration: _frame(s),
            clipBehavior: Clip.antiAlias,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: s.disabled ? null : () => _toggle(context, s),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 4 / 3,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          FoodImage(asset: option.imageAsset ?? '', radius: 0),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: _Mark(
                              selected: s.selected,
                              single: s.single,
                            ),
                          ),
                          if (s.unavailable)
                            const Positioned(
                              left: 8,
                              bottom: 8,
                              child: _Pill('Indisponible'),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            option.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(s.priceLabel, style: _priceStyle(context, s)),
                          _Meta(s),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.ink.withValues(alpha: 0.85),
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Text(
      label,
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: Colors.white),
    ),
  );
}

/// Full-width row: options without photo, and every option that can be
/// taken several times (it then ends with a − n + control).
class OptionRow extends StatelessWidget {
  const OptionRow({super.key, required this.group, required this.option});
  final ModifierGroup group;
  final ModifierOption option;

  @override
  Widget build(BuildContext context) {
    final s = OptionState(
      context.watch<FoodBuilderController>(),
      group,
      option,
    );
    final t = Theme.of(context).textTheme;
    final counted = !s.single && option.maxQuantity > 1;
    final dim = s.disabled && !s.selected;
    return Semantics(
      inMutuallyExclusiveGroup: s.single,
      checked: counted ? null : s.selected,
      enabled: !s.disabled,
      child: Opacity(
        opacity: dim ? 0.55 : 1,
        child: AnimatedContainer(
          duration: _d(context, AppMotion.fast),
          decoration: _frame(s),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: s.disabled || counted ? null : () => _toggle(context, s),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      if (option.imageAsset != null) ...[
                        FoodImage(
                          asset: option.imageAsset!,
                          width: 52,
                          height: 52,
                          radius: AppRadius.sm,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              option.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(s.priceLabel, style: _priceStyle(context, s)),
                            if (counted && s.quantity > 1)
                              Text(
                                '${Formatters.price(option.priceDelta)} l’unité',
                                style: t.labelSmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            _Meta(s),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (counted)
                        OptionQuantityControl(state: s)
                      else
                        _Mark(selected: s.selected, single: s.single),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [−] n [+] for an extra that can be added several times. Units and caps
/// come from the engine (`canIncrement`, `setOptionQuantity`).
class OptionQuantityControl extends StatelessWidget {
  const OptionQuantityControl({super.key, required this.state});
  final OptionState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final n = s.quantity;
    void set(int value) {
      HapticFeedback.selectionClick();
      context.read<FoodBuilderController>().setOptionQuantity(
        s.group,
        s.option,
        value,
      );
    }

    Widget button(
      String label,
      IconData icon,
      VoidCallback? onTap,
    ) => Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: _d(context, AppMotion.fast),
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: onTap == null ? AppColors.border : AppColors.primaryDeep,
              ),
              child: Icon(
                icon,
                size: 18,
                color: onTap == null ? AppColors.secondaryText : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          'Diminuer ${s.option.label}',
          Icons.remove,
          n > 0 && !s.submitting ? () => set(n - 1) : null,
        ),
        SizedBox(
          width: 26,
          child: Semantics(
            label: '${s.option.label} : $n',
            liveRegion: true,
            excludeSemantics: true,
            child: Text(
              '$n',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        button(
          'Augmenter ${s.option.label}',
          Icons.add,
          s.canIncrement ? () => set(n + 1) : null,
        ),
      ],
    );
  }
}

/// Light chip for several choices without photo (sauces, toppings): label
/// and supplement in one pill; the reasons a chip is greyed are listed
/// under the group (see `GroupSection`).
class OptionChip extends StatelessWidget {
  const OptionChip({super.key, required this.group, required this.option});
  final ModifierGroup group;
  final ModifierOption option;

  @override
  Widget build(BuildContext context) {
    final s = OptionState(
      context.watch<FoodBuilderController>(),
      group,
      option,
    );
    final t = Theme.of(context).textTheme;
    final fg = s.selected ? Colors.white : AppColors.text;
    return Semantics(
      checked: s.selected,
      enabled: !s.disabled,
      child: Opacity(
        opacity: s.disabled && !s.selected ? 0.55 : 1,
        child: Material(
          color: s.selected
              ? (s.issue != null ? AppColors.danger : AppColors.primaryDeep)
              : AppColors.white,
          shape: StadiumBorder(
            side: BorderSide(
              color: s.selected ? Colors.transparent : AppColors.border,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: s.disabled ? null : () => _toggle(context, s),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (s.selected) ...[
                      const PopIn(
                        child: Icon(Icons.check, size: 16, color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        option.label,
                        overflow: TextOverflow.ellipsis,
                        style: t.labelLarge?.copyWith(fontSize: 15, color: fg),
                      ),
                    ),
                    if (option.allergens.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: s.selected ? Colors.white : AppColors.warning,
                        semanticLabel: 'Contient des allergènes',
                      ),
                    ],
                    if (option.priceDelta != 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        s.priceLabel,
                        style: t.labelMedium?.copyWith(
                          color: s.selected
                              ? Colors.white
                              : AppColors.secondaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
