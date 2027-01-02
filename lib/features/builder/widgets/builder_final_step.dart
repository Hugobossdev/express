import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/widgets/builder_recap.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/theme.dart';

/// Last step: what the kitchen should know (removals, spice, preferences,
/// instructions), then the full review before the cart.
class BuilderFinalStep extends StatefulWidget {
  const BuilderFinalStep({super.key, this.changesKey});

  /// Lets the action bar scroll back to what must be read.
  final Key? changesKey;

  @override
  State<BuilderFinalStep> createState() => _BuilderFinalStepState();
}

class _BuilderFinalStepState extends State<BuilderFinalStep> {
  // Seeded from the controller, so text typed earlier survives a step change.
  late final TextEditingController _controller = TextEditingController(
    text: context.read<FoodBuilderController>().instructions,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    Widget title(String text, [String? hint]) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(text, style: t.titleMedium)),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                hint,
                style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
              ),
            ),
        ],
      ),
    );
    FilterChip chip(String label, bool selected, VoidCallback onTap) =>
        FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: selected,
          checkmarkColor: Colors.white,
          onSelected: (_) {
            HapticFeedback.selectionClick();
            onTap();
          },
          labelStyle: t.labelLarge?.copyWith(
            color: selected ? Colors.white : AppColors.text,
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CompositionChanges(key: widget.changesKey),
        if (b.product.removableIngredients.isNotEmpty) ...[
          title(
            'Retirer des ingrédients (gratuit)',
            'Touche un ingrédient pour le retirer de ton plat.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in b.product.removableIngredients)
                chip(
                  r.label,
                  b.removals.contains(r.id),
                  () => b.toggleRemoval(r.id),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
        ],
        if (b.genericSpiceAllowed) ...[
          title('Niveau de piment'),
          const _SpiceSelector(),
          const SizedBox(height: AppSpacing.l),
        ],
        if (b.genericPreferencesAllowed) ...[
          title(
            'Préférences',
            'Transmises à la cuisine. Pour retirer un ingrédient, utilise la liste ci-dessus.',
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in b.preferenceOptions)
                chip(p, b.preferences.contains(p), () => b.togglePreference(p)),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
        ],
        if (b.legacyNote)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.m),
            child: Text(
              'Consignes enregistrées : vérifie et modifie le texte ci-dessous.',
            ),
          ),
        TextField(
          controller: _controller,
          maxLength: 160,
          minLines: 2,
          maxLines: 4,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          onChanged: b.setInstructions,
          // Keeps the field and its counter above the keyboard.
          scrollPadding: const EdgeInsets.only(bottom: 160),
          decoration: const InputDecoration(
            labelText: 'Instructions pour la cuisine',
            hintText: 'Ex. sauces à part, couverts inutiles…',
            alignLabelWithHint: true,
          ),
        ),
        for (final warning in b.instructionWarnings)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s),
            child: Semantics(
              liveRegion: true,
              child: AppNotice(tone: AppNoticeTone.warning, message: warning),
            ),
          ),
        const SizedBox(height: AppSpacing.l),
        title('Vérifie ta composition'),
        Container(
          padding: const EdgeInsets.all(AppSpacing.m),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
          ),
          child: CompositionDetails(
            onEdit: b.goTo,
            // The field sits right above: no second copy of the text.
            showInstructions: false,
          ),
        ),
        if (b.allergens.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          AppNotice(
            title: 'Allergènes de ta composition',
            tone: AppNoticeTone.warning,
            icon: Icons.warning_amber,
            message:
                '${b.allergens.join(', ')}.\n'
                'Liste déclarée par la cuisine ; des traces d’autres allergènes restent possibles.',
          ),
        ],
        if (!b.isComplete) ...[
          const SizedBox(height: AppSpacing.m),
          AppNotice(
            title: b.product.available
                ? 'Choix obligatoires manquants'
                : 'Produit indisponible',
            tone: AppNoticeTone.danger,
            icon: Icons.error_outline,
            message: b.missingRequirements.join('\n'),
          ),
        ],
        const SizedBox(height: AppSpacing.m),
      ],
    );
  }
}

/// Everything that changed since the composition was saved, named one by one.
class CompositionChanges extends StatelessWidget {
  const CompositionChanges({super.key});

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final lost = b.lostRemovals.map((label) => '« Sans $label »').join(', ');
    final changes = [
      if (b.droppedChoices.isNotEmpty)
        'Ces choix ne sont plus proposés et ont été retirés : ${b.droppedChoices.join(', ')}.',
      if (b.lostVariant case final label?)
        b.product.variants.isEmpty
            ? 'La variante « $label » n’est plus proposée.'
            : 'La variante « $label » n’est plus disponible : choisis-en une autre.',
      if (b.priceChange case final price?)
        'Enregistrée à ${Formatters.price(price.saved)}, aujourd’hui ${Formatters.price(price.today)} l’unité.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b.lostRemovals.isNotEmpty) ...[
          AppNotice(
            title: 'Attention à ce que tu évites',
            tone: AppNoticeTone.danger,
            icon: Icons.warning_amber,
            message:
                '$lost n’est plus possible : ton plat pourra en contenir. En cas d’allergie, choisis un autre plat.',
          ),
          if (b.needsRemovalConfirmation) ...[
            const SizedBox(height: AppSpacing.s),
            OutlinedButton(
              onPressed: b.confirmLostRemovals,
              child: const Text('J’ai compris'),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
        ],
        if (changes.isNotEmpty) ...[
          AppNotice(
            title: 'Ce qui a changé',
            tone: AppNoticeTone.warning,
            message: changes.join('\n'),
          ),
          const SizedBox(height: AppSpacing.m),
        ],
      ],
    );
  }
}

/// The controller's spice levels as one segmented control, heat shown by
/// the number of flames (none for « Sans piment »).
class _SpiceSelector extends StatelessWidget {
  const _SpiceSelector();

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    const levels = FoodBuilderController.spiceLevels;
    return Row(
      children: [
        for (final (i, level) in levels.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Builder(
              builder: (context) {
                final selected = b.spiceLevel == level;
                return Semantics(
                  inMutuallyExclusiveGroup: true,
                  checked: selected,
                  label: level,
                  excludeSemantics: true,
                  onTap: () => b.setSpiceLevel(level),
                  child: Material(
                    color: selected ? AppColors.action : AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      side: BorderSide(
                        color: selected ? AppColors.action : AppColors.border,
                      ),
                    ),
                    child: InkWell(
                      customBorder: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        b.setSpiceLevel(level);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 18,
                                child: i == 0
                                    ? Icon(
                                        Icons.block,
                                        size: 16,
                                        color: selected
                                            ? Colors.white
                                            : AppColors.secondaryText,
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List.generate(
                                          i,
                                          (_) => Icon(
                                            Icons.local_fire_department,
                                            size: 16,
                                            color: selected
                                                ? Colors.white
                                                : AppColors.primary,
                                          ),
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 4),
                              AnimatedDefaultTextStyle(
                                duration: AppMotion.fast,
                                style: t.labelMedium!.copyWith(
                                  color: selected
                                      ? Colors.white
                                      : AppColors.text,
                                ),
                                child: Text(
                                  level,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}
