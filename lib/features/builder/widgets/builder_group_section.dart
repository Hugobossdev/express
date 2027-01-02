import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/widgets/builder_options.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/theme.dart';

/// One modifier group, drawn after the shape of its data:
/// - options with photos → visual cards in a grid;
/// - several choices without photo → light chips (sauces, toppings);
/// - otherwise, and for extras taken several times → full-width rows.
class GroupSection extends StatelessWidget {
  const GroupSection({super.key, required this.group, required this.showTitle});
  final ModifierGroup group;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final single = group.selection == ModifierSelection.single;
    final counted = !single && group.options.any((o) => o.maxQuantity > 1);
    final photos = group.options.any((o) => o.imageAsset != null);

    final Widget options;
    if (photos && !counted) {
      options = _CardGrid(group: group);
    } else if (!single &&
        !photos &&
        !counted &&
        !group.options.any((o) => o.servings.isNotEmpty)) {
      options = _ChipCloud(group: group);
    } else {
      options = Column(
        children: [
          for (final o in group.options)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s),
              child: OptionRow(group: group, option: o),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle)
          Semantics(
            header: true,
            child: Text(group.title, style: t.titleMedium),
          ),
        // A subtitle that only repeats the rule line below is dropped.
        if (group.subtitle != null &&
            group.subtitle!.trim() != '${_need(group)} · ${_rule(group)}')
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              group.subtitle!,
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
          ),
        const SizedBox(height: AppSpacing.s),
        _RuleLine(group: group),
        const SizedBox(height: AppSpacing.s + 4),
        _Replacements(group: group),
        options,
      ],
    );
  }
}

String _need(ModifierGroup g) => g.min > 0 ? 'Obligatoire' : 'Facultatif';

String _rule(ModifierGroup g) => g.selection == ModifierSelection.single
    ? '1 choix'
    : g.min == 0
    ? 'jusqu\'à ${g.max}'
    : g.min == g.max
    ? '${g.min} choix'
    : '${g.min} à ${g.max} choix';

/// "Obligatoire · 1 choix" on the left, what is left to do on the right,
/// both computed from the group's real min / max and the engine's units.
class _RuleLine extends StatelessWidget {
  const _RuleLine({required this.group});
  final ModifierGroup group;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final g = group;
    final single = g.selection == ModifierSelection.single;
    final units = b.unitsIn(g.id);
    final ok = b.groupSatisfied(g);
    final rule = _rule(g);
    final left = g.max - units;
    final status = !ok
        ? (units < g.min
              ? (single ? 'À choisir' : 'Encore ${g.min - units}')
              : 'À corriger')
        : single
        ? (units > 0 ? 'Choisi' : 'Aucun choix')
        : left <= 0
        ? 'Maximum atteint'
        : '$left restant${left > 1 ? 's' : ''}';
    final muted = t.labelMedium?.copyWith(color: AppColors.secondaryText);
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_need(g), style: muted),
              Text('·', style: muted),
              Text(rule, style: muted),
            ],
          ),
        ),
        Semantics(
          liveRegion: true,
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: Container(
              key: ValueKey(status),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: ok
                    ? AppColors.success.withValues(alpha: 0.1)
                    : AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    ok ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 14,
                    color: ok ? AppColors.success : AppColors.primaryDeep,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    status,
                    style: t.labelSmall?.copyWith(color: AppColors.text),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A choice that ran out since it was made: named, with what can really
/// replace it. Nothing is swapped until the customer taps one.
class _Replacements extends StatelessWidget {
  const _Replacements({required this.group});
  final ModifierGroup group;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final gone = group.options.where(
      (o) => !o.available && b.isSelected(group.id, o.id),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final option in gone) ...[
          AppNotice(
            tone: AppNoticeTone.warning,
            message: b.replacementsFor(group, option).isEmpty
                ? '${option.label} n’est plus disponible et rien ne peut le remplacer ici : retire ce choix.'
                : '${option.label} n’est plus disponible. Choisis par quoi le remplacer, le reste ne change pas.',
          ),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: AppSpacing.s,
            runSpacing: AppSpacing.s,
            children: [
              for (final r in b.replacementsFor(group, option))
                OutlinedButton(
                  onPressed: b.submitting
                      ? null
                      : () => b.replace(group, option, r.option),
                  child: Text(
                    '${r.option.label} (${r.difference == 0 ? 'même prix' : Formatters.priceDelta(r.difference)})',
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
        ],
      ],
    );
  }
}

class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.group});
  final ModifierGroup group;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = box.maxWidth >= 560 ? 3 : 2;
      const gap = AppSpacing.s + 4;
      final rows = <List<ModifierOption>>[];
      for (var i = 0; i < group.options.length; i += cols) {
        rows.add(group.options.skip(i).take(cols).toList());
      }
      return Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: gap),
              // Cards of a row share one height whatever their text length.
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cols; i++) ...[
                      if (i > 0) const SizedBox(width: gap),
                      Expanded(
                        child: i < row.length
                            ? OptionCard(group: group, option: row[i])
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _ChipCloud extends StatelessWidget {
  const _ChipCloud({required this.group});
  final ModifierGroup group;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    // Chips carry no second line: their allergens and blocking reasons are
    // spelled out below, so nothing is only a colour or an icon.
    final notes = <String>[
      for (final o in group.options) ...[
        if (OptionState(b, group, o).problem case final p?) '${o.label} : $p',
        if (o.allergens.isNotEmpty)
          '${o.label} : contient ${o.allergens.join(', ')}',
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            for (final o in group.options) OptionChip(group: group, option: o),
          ],
        ),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              n,
              style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
            ),
          ),
      ],
    );
  }
}
