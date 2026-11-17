import '../../shared/widgets/data_notices.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/choice_tile.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-14 — Food Builder. Multi-step configurator with live price recomputation.
class FoodBuilderPage extends StatelessWidget {
  const FoodBuilderPage({
    super.key,
    required this.productId,
    this.quantity = 1,
    this.variantId,
    this.cartItemId,
  });
  final int quantity;
  final String productId;
  final String? variantId, cartItemId;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final product = catalog.byId(productId);

    if (catalog.state == LoadState.loading || catalog.state == LoadState.idle) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Compose ton plat')),
        body: const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 3),
        ),
      );
    }
    if (catalog.state == LoadState.error) {
      return Scaffold(
        appBar: AppBar(title: const Text('Personnalisation')),
        body: AppStateMessage(
          icon: Icons.wifi_off_rounded,
          title: 'Catalogue indisponible',
          message: 'La composition ne peut pas être chargée. Tes articles restent dans le panier.',
          actionLabel: 'Réessayer',
          onAction: catalog.load,
        ),
      );
    }
    if (product?.isCake == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.go(AppRoutes.configure(product!, variantId: variantId));
        }
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final CartItem? original = cartItemId == null
        ? null
        : context
              .read<CartController>()
              .items
              .where(
                (item) => item.id == cartItemId && item.productId == productId,
              )
              .firstOrNull;
    if (product == null ||
        (cartItemId == null &&
            product.modifierGroups.isEmpty &&
            product.variants.isEmpty) ||
        (cartItemId != null && original == null)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Compose ton plat')),
        body: AppStateMessage(
          icon: Icons.tune_rounded,
          title: 'Composition indisponible',
          message: cartItemId != null
              ? 'Cet article a changé. Rouvre-le depuis le panier.'
              : 'Ce plat ne propose pas de personnalisation.',
          actionLabel: 'Voir le catalogue',
          onAction: () => context.go(AppRoutes.explore),
        ),
      );
    }

    return ChangeNotifierProvider(
      key: ValueKey('$productId:$variantId:$cartItemId'),
      create: (_) => FoodBuilderController(
        product,
        variantId: variantId,
        initialItem: original,
      )..setQuantity(original?.quantity ?? quantity),
      child: const AccessibleActions(child: _BuilderView()),
    );
  }
}

class _BuilderView extends StatelessWidget {
  const _BuilderView();

  Future<void> _addToCart(BuildContext context, FoodBuilderController b) async {
    if (b.submitting ||
        !b.isComplete ||
        !context.read<CatalogController>().canOrder) {
      return;
    }
    b.setSubmitting(true);
    final item = b.buildCartItem();
    final cart = context.read<CartController>();
    final router = GoRouter.of(context);
    try {
      if (context.read<SessionController>().isAuthenticated) {
        await context.read<PricingRepository>().validateCustomization(item);
      }
      if (b.original != null) {
        await cart.replaceItem(b.original!, item);
      } else {
        await cart.addItem(item);
      }
      HapticFeedback.lightImpact();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiException &&
                    (error.statusCode == 400 || error.statusCode == 409)
                ? 'Cette composition n’est plus valide (option modifiée ou indisponible). Vérifie tes choix.'
                : 'Impossible de valider la composition. Réessaie dans un instant.',
          ),
        ),
      );
      return;
    } finally {
      if (context.mounted) b.setSubmitting(false);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.read<SessionController>().isAuthenticated
              ? (b.original == null
                    ? '${b.product.name} personnalisé ajouté au panier'
                    : 'Composition mise à jour')
              : 'Composition ajoutée. Le prix et la disponibilité seront validés après connexion.',
        ),
        persist: false,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Panier',
          textColor: Colors.white,
          onPressed: () => router.go(AppRoutes.cart),
        ),
      ),
    );
    context.go(AppRoutes.cart);
  }

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final steps = b.steps;
    final step = steps[b.stepIndex];
    final provenance = ProvenanceNotice(provenance: b.product.provenance);
    // Read first on the opening and closing steps; in between, the choices
    // come first and the same notice follows them.
    final noticeFirst = b.stepIndex == 0 || step.groups.isEmpty;
    // What this step still needs, said next to the action.
    final missing = b.isLastStep || b.canContinue
        ? null
        : !b.variantSatisfied
        ? 'Choisis une variante disponible.'
        : step.groups
              .where((g) => !b.groupSatisfied(g))
              .map(b.requirementOf)
              .firstOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(b.product.name),
        leading: IconButton(
          tooltip: 'Fermer',
          icon: const Icon(Icons.close_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.home),
        ),
      ),
      body: AbsorbPointer(
        absorbing: b.submitting,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                0,
                AppSpacing.m,
                AppSpacing.s,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: StepProgressBar(
                      current: b.stepIndex,
                      total: b.totalSteps,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    'Étape ${b.stepIndex + 1} sur ${b.totalSteps}',
                    style: t.labelMedium?.copyWith(
                      color: AppColors.secondaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              // Each step enters once and opens at its top.
              child: EntranceGroup(
                trigger: b.stepIndex,
                child: ListView(
                  key: ValueKey<int>(b.stepIndex),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.m,
                    AppSpacing.xs,
                    AppSpacing.m,
                    AppSpacing.xl,
                  ),
                  children: [
                    EntranceItem(
                      index: 0,
                      child: Semantics(
                        header: true,
                        child: Text(
                          step.title,
                          style: t.titleLarge?.copyWith(
                            fontSize: 22,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s + 4),
                    if (b.stepIndex == 0 && b.product.variants.isNotEmpty) ...[
                      Text('Variante', style: t.titleMedium),
                      const SizedBox(height: AppSpacing.s + 2),
                      for (final variant in b.product.variants)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s),
                          child: ChoiceTile(
                            title: variant.label,
                            selected: b.variant?.id == variant.id,
                            enabled: variant.available && !b.submitting,
                            onTap: () => b.setVariant(variant),
                            trailing: Text(
                              variant.available
                                  ? Formatters.price(
                                      b.product.basePrice + variant.priceDelta,
                                    )
                                  : 'Épuisé',
                              style: t.labelLarge?.copyWith(
                                color:
                                    b.variant?.id == variant.id &&
                                        variant.available
                                    ? AppColors.action
                                    : AppColors.secondaryText,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (!b.variantSatisfied)
                        const AppNotice(
                          tone: AppNoticeTone.warning,
                          message: 'Choisis une variante disponible. Si elles sont toutes épuisées, réessaie plus tard.',
                        ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    if (b.stepIndex == 0 && b.droppedChoices.isNotEmpty) ...[
                      AppNotice(
                        title: 'Composition mise à jour',
                        tone: AppNoticeTone.warning,
                        icon: Icons.info_outline,
                        message:
                            'Ces choix ne sont plus proposés et ont été retirés : '
                            '${b.droppedChoices.join(', ')}. Vérifie ta composition.',
                      ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    if (b.clearedNotice != null) ...[
                      AppNotice(
                        tone: AppNoticeTone.warning,
                        message: b.clearedNotice!,
                      ),
                      const SizedBox(height: AppSpacing.m),
                    ],
                    if (noticeFirst) provenance,
                    if (step.groups.isEmpty)
                      const _PreferencesStep()
                    else
                      for (final (index, g) in step.groups.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.l),
                          child: EntranceItem(
                            index: index + 1,
                            child: _GroupSection(
                              group: g,
                              // A step made of one group already carries its
                              // title as the heading.
                              showTitle: step.groups.length > 1,
                            ),
                          ),
                        ),
                    if (!noticeFirst) provenance,
                    if (step.groups.isNotEmpty) ...[
                      const _LiveRecap(),
                      const SizedBox(height: AppSpacing.m),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (missing != null) ...[
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Text(
                        missing,
                        style: t.bodySmall?.copyWith(color: AppColors.text),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s + 2),
            ],
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Prix indicatif, vérifié avant la commande',
                        style: t.labelSmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...previous, ?current],
                        ),
                        child: FittedBox(
                          key: ValueKey<int>(b.totalPrice),
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.price(b.totalPrice),
                            maxLines: 1,
                            style: t.titleLarge?.copyWith(
                              fontSize: 21,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                QuantityStepper(value: b.quantity, onChanged: b.setQuantity),
              ],
            ),
            const SizedBox(height: AppSpacing.s + 4),
            Row(
              children: [
                if (b.stepIndex > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: b.back,
                      child: const Text('Retour'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s + 4),
                ],
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: b.isLastStep
                        ? (b.isComplete &&
                                  !b.submitting &&
                                  context.watch<CatalogController>().canOrder &&
                                  !context.watch<CartController>().busy
                              ? () => _addToCart(context, b)
                              : null)
                        : (b.canContinue && !b.submitting ? b.next : null),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    // A long label shrinks a little instead of wrapping.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        !b.isLastStep
                            ? (b.canContinue
                                  ? 'Continuer'
                                  : 'Complète cette étape')
                            : b.submitting
                            ? 'Enregistrement…'
                            : b.isComplete
                            ? (b.original == null
                                  ? 'Ajouter au panier'
                                  : 'Enregistrer la composition')
                            : b.product.available
                            ? 'Choix obligatoires manquants'
                            : 'Produit indisponible',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupSection extends StatelessWidget {
  const _GroupSection({required this.group, required this.showTitle});
  final ModifierGroup group;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final count = b.unitsIn(group.id);
    final ok = b.groupSatisfied(group);
    final subtitle = group.subtitle == null
        ? null
        : Text(
            group.subtitle!,
            style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
          );
    // How many are chosen out of how many: the pictogram says whether the
    // rule is met, the figures stay in ink.
    final counter = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: (ok ? AppColors.success : AppColors.primary).withValues(
          alpha: 0.12,
        ),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle : Icons.error_outline,
            size: 14,
            color: ok ? AppColors.success : AppColors.action,
          ),
          const SizedBox(width: 5),
          Text(
            group.max == group.min
                ? '$count/${group.max}'
                : '$count/${group.max} max',
            style: t.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: showTitle
                  ? Text(group.title, style: t.titleMedium)
                  : (subtitle ?? const SizedBox.shrink()),
            ),
            const SizedBox(width: AppSpacing.s),
            if (group.selection == ModifierSelection.multiple &&
                group.options.any((o) => o.maxQuantity > 1)) ...[
              Text(
                'jusqu\'à ${group.max}',
                style: t.labelSmall?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(width: AppSpacing.s),
            ],
            counter,
          ],
        ),
        if (showTitle && subtitle != null)
          Padding(padding: const EdgeInsets.only(top: 2), child: subtitle),
        const SizedBox(height: AppSpacing.s + 4),
        ...group.options.map(
          (o) => Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.s),
            child: _OptionTile(group: group, option: o),
          ),
        ),
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.group, required this.option});
  final ModifierGroup group;
  final ModifierOption option;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final selected = b.isSelected(group.id, option.id);
    final blocked = b.isBlocked(group, option);
    final reason = b.blockedReason(group, option);
    final issue = b.selectedIssue(group, option);
    final maxed =
        !selected &&
        group.selection == ModifierSelection.multiple &&
        b.unitsIn(group.id) >= group.max;
    final counted =
        group.selection == ModifierSelection.multiple && option.maxQuantity > 1;
    final disabled = b.submitting || blocked || maxed;
    final single = group.selection == ModifierSelection.single;

    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: Semantics(
        inMutuallyExclusiveGroup: single,
        checked: selected,
        enabled: !disabled,
        child: Material(
          color: selected ? AppColors.surfaceSoft : AppColors.white,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: disabled || counted ? null : () => b.toggle(group, option),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: issue != null
                      ? AppColors.danger
                      : selected
                      ? AppColors.action
                      : AppColors.border,
                  width: selected ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  if (option.imageAsset != null) ...[
                    FoodImage(
                      asset: option.imageAsset!,
                      width: 48,
                      height: 48,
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
                          style: t.titleSmall?.copyWith(fontSize: 15),
                        ),
                        if (option.allergens.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 13,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    option.allergens.join(', '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.labelSmall?.copyWith(
                                      color: AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (issue != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              issue,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelSmall?.copyWith(
                                color: AppColors.danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        if (disabled && reason != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              maxed ? 'Limite de choix atteinte' : reason,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelSmall?.copyWith(
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    Formatters.priceDelta(option.priceDelta),
                    style: t.labelLarge?.copyWith(
                      color: option.priceDelta == 0
                          ? AppColors.secondaryText
                          : AppColors.action,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (counted)
                    _QuantityCounter(group: group, option: option)
                  else
                    // A radio for one choice, a box for several; an empty
                    // mark stays visible on white.
                    Icon(
                      single
                          ? (selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked)
                          : (selected
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded),
                      size: 22,
                      color: selected
                          ? AppColors.action
                          : AppColors.secondaryText,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [−] n [+] for an option that can be taken several times.
class _QuantityCounter extends StatelessWidget {
  const _QuantityCounter({required this.group, required this.option});
  final ModifierGroup group;
  final ModifierOption option;

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final n = b.isSelected(group.id, option.id) ? b.quantityOf(option.id) : 0;
    Widget button(String label, IconData icon, VoidCallback? onTap) =>
        Semantics(
          label: label,
          button: true,
          enabled: onTap != null,
          excludeSemantics: true,
          onTap: onTap,
          child: InkResponse(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                icon,
                color: onTap == null
                    ? AppColors.secondaryText
                    : AppColors.action,
              ),
            ),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(
          'Diminuer ${option.label}',
          Icons.remove_circle_outline,
          n > 0 && !b.submitting
              ? () => b.setOptionQuantity(group, option, n - 1)
              : null,
        ),
        SizedBox(
          width: 24,
          child: Semantics(
            label: '${option.label} : $n',
            excludeSemantics: true,
            child: Text('$n', textAlign: TextAlign.center),
          ),
        ),
        button(
          'Augmenter ${option.label}',
          Icons.add_circle_outline,
          b.canIncrement(group, option)
              ? () => b.setOptionQuantity(group, option, n + 1)
              : null,
        ),
      ],
    );
  }
}

class _LiveRecap extends StatelessWidget {
  const _LiveRecap();

  @override
  Widget build(BuildContext context) {
    final b = context.watch<FoodBuilderController>();
    final t = Theme.of(context).textTheme;
    final mods = b.selectedModifiers;
    final removed = b.selectedRemovals;
    if (mods.isEmpty && removed.isEmpty) return const SizedBox.shrink();
    return AppCard(
      color: AppColors.surfaceSoft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 18,
                color: AppColors.primaryDark,
              ),
              const SizedBox(width: 8),
              Text('Ta composition', style: t.titleSmall),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          SummaryRow(
            label: b.product.name,
            value: Formatters.price(b.basePrice),
          ),
          if (b.variant != null) Text(b.variant!.label, style: t.bodySmall),
          ...mods.map(
            (m) => SummaryRow(
              label:
                  '  ${m.quantity > 1 ? '${m.quantity}× ' : ''}${m.optionLabel}',
              value: Formatters.priceDelta(m.lineDelta),
            ),
          ),
          ...removed.map((r) => Text('  Sans ${r.label}', style: t.bodySmall)),
          const Divider(height: 18),
          SummaryRow(
            label: 'Prix unitaire',
            value: Formatters.price(b.unitPrice),
            emphasize: true,
          ),
        ],
      ),
    );
  }
}

/// Final step: spice level, preferences, instructions and full recap.
class _PreferencesStep extends StatefulWidget {
  const _PreferencesStep();

  @override
  State<_PreferencesStep> createState() => _PreferencesStepState();
}

class _PreferencesStepState extends State<_PreferencesStep> {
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (b.product.removableIngredients.isNotEmpty) ...[
          Text('Retirer des ingrédients (gratuit)', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: b.product.removableIngredients.map((r) {
              final selected = b.removals.contains(r.id);
              return FilterChip(
                label: Text(r.label),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => b.toggleRemoval(r.id),
                labelStyle: t.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppColors.text,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
        if (b.genericSpiceAllowed) ...[
          Text('Niveau de piment', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: FoodBuilderController.spiceLevels.map((s) {
              final selected = b.spiceLevel == s;
              return ChoiceChip(
                label: Text(s),
                selected: selected,
                onSelected: (_) => b.setSpiceLevel(s),
                labelStyle: t.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppColors.text,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.l),
        ],
        if (b.genericPreferencesAllowed) ...[
          Text('Préférences', style: t.titleMedium),
          const SizedBox(height: AppSpacing.s),
          Text(
            'Ces consignes sont transmises à la cuisine. Pour un retrait d’ingrédient calculé, utilise les options proposées.',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: FoodBuilderController.preferenceTags.map((p) {
              final selected = b.preferences.contains(p);
              return FilterChip(
                label: Text(p),
                selected: selected,
                showCheckmark: false,
                onSelected: (_) => b.togglePreference(p),
                labelStyle: t.labelLarge?.copyWith(
                  color: selected ? Colors.white : AppColors.text,
                ),
              );
            }).toList(),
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
          maxLines: 3,
          onChanged: b.setInstructions,
          decoration: const InputDecoration(
            labelText: 'Instructions pour la cuisine',
            hintText: 'Ex. livrer les sauces à part',
            counterText: '',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        const _LiveRecap(),
        if (b.allergens.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          AppNotice(
            title: 'Allergènes de ta composition',
            tone: AppNoticeTone.warning,
            icon: Icons.warning_amber_rounded,
            message:
                '${b.allergens.join(', ')}. Cuisine partagée : la présence de traces ne peut pas être exclue.',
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
