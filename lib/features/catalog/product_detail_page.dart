import '../../shared/widgets/data_notices.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/catalog/dish_reviews_sheet.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/choice_tile.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

import '../../core/validation/user_error_message.dart';

/// EX-12 / EX-13 — Fiche produit détaillée avec variantes.
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.productId, this.heroTag});
  final String productId;

  /// Tag of the card photo that opened this page (see [ProductPhotoHero]).
  final Object? heroTag;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  ProductVariant? _variant;
  int _quantity = 1;
  final TextEditingController _note = TextEditingController();
  bool _initialized = false;
  bool _adding = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _initFor(Product product) {
    if (_initialized) return;
    _initialized = true;
    final available = product.variants.where((v) => v.available).toList();
    _variant =
        available.where((v) => v.isDefault).firstOrNull ??
        available.firstOrNull;
  }

  int _unitPrice(Product p) => p.basePrice + (_variant?.priceDelta ?? 0);

  Future<void> _addToCart(Product product) async {
    if (_adding || !context.read<CatalogController>().canOrder) return;
    setState(() => _adding = true);
    final item = CartItem.fromBuilder(
      id: 'ci_${DateTime.now().microsecondsSinceEpoch}',
      product: product,
      variant: _variant,
      modifiers: const [],
      quantity: _quantity,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    );
    try {
      await context.read<CartController>().addItem(item);
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ajout non confirmé : ${userErrorMessage(e)}'),
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _adding = false);
    }
    if (!mounted) return;
    final router = GoRouter.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product.name} ajouté au panier'),
        // Screen-reader users need time to reach "Voir".
        persist: MediaQuery.accessibleNavigationOf(context),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Voir',
          textColor: Colors.white,
          onPressed: () => router.go(AppRoutes.cart),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      AccessibleActions(child: _buildContent(context));

  Widget _buildContent(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final product = catalog.byId(widget.productId);

    if (product == null &&
        (catalog.state == LoadState.loading ||
            catalog.state == LoadState.idle)) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Chargement…')),
        body: const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 3),
        ),
      );
    }
    if (product == null && catalog.state == LoadState.error) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chargement impossible')),
        body: AppStateMessage(
          icon: Icons.wifi_off,
          title: 'Catalogue indisponible',
          message: 'Impossible de vérifier ce plat. Réessaie.',
          actionLabel: 'Réessayer',
          onAction: catalog.load,
        ),
      );
    }
    if (product == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Plat introuvable')),
        body: AppStateMessage(
          icon: Icons.no_meals_outlined,
          title: catalog.scopeAvailable
              ? 'Plat introuvable'
              : 'Offre non disponible pour cette zone',
          message: catalog.scopeAvailable
              ? 'Ce plat n\'existe plus dans le catalogue.'
              : 'Vérifie la zone de livraison pour consulter son offre.',
          actionLabel: 'Retour au catalogue',
          onAction: () => context.go(AppRoutes.explore),
        ),
      );
    }
    _initFor(product);

    final t = Theme.of(context).textTheme;
    final isFavorite = catalog.isFavorite(product.id);
    final sectionTitle = t.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w600,
    );
    final ingredients = _ingredientsFor(product);
    final canProceed =
        product.available &&
        catalog.canOrder &&
        (product.variants.isEmpty || _variant != null);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: CatalogFreshnessNotice()),
          SliverAppBar(
            expandedHeight: 320,
            pinned: true,
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
            leading: const _GlassBackButton(),
            titleSpacing: 4,
            // The name takes over the bar once the photo has scrolled away.
            title: _CollapsedTitle(product.name),
            actions: [
              _GlassIconButton(
                icon: isFavorite ? Icons.favorite : Icons.favorite_border,
                color: isFavorite ? AppColors.primaryDeep : AppColors.text,
                label: isFavorite
                    ? 'Retirer des favoris'
                    : 'Ajouter aux favoris',
                onTap: () => toggleFavoriteOrSignIn(context, product),
              ),
              const SizedBox(width: AppSpacing.s),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: product.available ? 1 : 0.6,
                    child: ProductPhotoHero(
                      tag: widget.heroTag,
                      child: FoodImage(
                        asset: product.imageAsset,
                        width: MediaQuery.sizeOf(context).width,
                        radius: 0,
                      ),
                    ),
                  ),
                  // The page rises over the photo as a rounded sheet.
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: 25,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(AppRadius.xl),
                        ),
                      ),
                    ),
                  ),
                  if (!product.available)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.text,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          'Momentanément épuisé',
                          style: t.titleSmall?.copyWith(color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                4,
                AppSpacing.m,
                AppSpacing.xl,
              ),
              child: EntranceGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EntranceItem(
                      index: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (product.badge != ProductBadge.none)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: ProductBadgeChip(badge: product.badge),
                            ),
                          Text(
                            product.name,
                            style: t.headlineSmall?.copyWith(
                              fontSize: 26,
                              height: 1.2,
                            ),
                          ),
                          if (product.rating case final rating?)
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                              ),
                              onPressed: () =>
                                  showDishReviews(context, product),
                              icon: const Icon(Icons.star, size: 18),
                              label: Text(rating.label),
                            ),
                          if (product.shortDescription.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                product.shortDescription,
                                style: t.bodyLarge?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ),
                          // The price reads before the options; it rolls
                          // when a variant changes it.
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.s),
                            child: RollingAmount(
                              value: _unitPrice(product),
                              child: Text(
                                product.configurable || product.isCake
                                    ? 'dès ${Formatters.price(product.basePrice)}'
                                    : Formatters.price(_unitPrice(product)),
                                style: t.titleLarge?.copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (product.imageAsset.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Photo du plat à venir.',
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ),
                          const SizedBox(height: AppSpacing.m),
                          Wrap(
                            spacing: AppSpacing.s,
                            runSpacing: AppSpacing.s,
                            children: [
                              _MetaPill(
                                icon: Icons.schedule,
                                label:
                                    'Préparation · ${product.prepMinutes} min',
                              ),
                              _MetaPill(
                                icon: product.configurable
                                    ? Icons.tune
                                    : Icons.restaurant_menu,
                                label: product.configurable
                                    ? 'Composable'
                                    : 'Plat à la carte',
                              ),
                              if (product.portion?.isNotEmpty == true)
                                _MetaPill(
                                  icon: Icons.room_service_outlined,
                                  label: 'Portion : ${product.portion}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (product.description.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.l),
                      EntranceItem(
                        index: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Description', style: sectionTitle),
                            const SizedBox(height: 6),
                            Text(
                              product.description,
                              style: t.bodyMedium?.copyWith(height: 1.5),
                            ),
                            if (product.provenance.photoCredit != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                product.provenance.photoCredit!,
                                style: t.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (product.variants.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.l),
                      EntranceItem(
                        index: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Variantes', style: sectionTitle),
                            const SizedBox(height: AppSpacing.s),
                            for (final v in product.variants)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _VariantOption(
                                  variant: v,
                                  selected: _variant?.id == v.id,
                                  onTap: () => setState(() => _variant = v),
                                ),
                              ),
                            if (_variant == null)
                              const AppNotice(
                                title: 'Variantes indisponibles',
                                message: 'Toutes les variantes sont momentanément épuisées. Réessaie plus tard.',
                                tone: AppNoticeTone.warning,
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.l),
                    EntranceItem(
                      index: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.modifierGroups.isEmpty
                                ? 'Composition'
                                : 'Personnalisation proposée',
                            style: sectionTitle,
                          ),
                          const SizedBox(height: AppSpacing.s),
                          if (ingredients.isEmpty)
                            Text(
                              'Composition détaillée à confirmer par la cuisine',
                              style: t.bodyMedium?.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final ingredient in ingredients)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Text(
                                      ingredient,
                                      style: t.labelMedium,
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.m),
                    if (product.provenance.isTest)
                      ProvenanceNotice(provenance: product.provenance),
                    // Information facultative : rien quand aucun allergène n'est déclaré.
                    if (product.allergens.isNotEmpty)
                      AppNotice(
                        title: 'Allergènes',
                        tone: AppNoticeTone.warning,
                        icon: Icons.warning_amber,
                        message: product.allergensNotice,
                      ),
                    if (!product.configurable) ...[
                      const SizedBox(height: AppSpacing.l),
                      TextField(
                        controller: _note,
                        maxLength: 120,
                        decoration: const InputDecoration(
                          labelText: 'Instructions pour la cuisine (optionnel)',
                          hintText: 'Ex. peu de piment, sans oignon',
                          counterText: '',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyActionBar(
        child: product.configurable || product.isCake
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'À partir de',
                          style: t.labelMedium?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.price(product.basePrice),
                            maxLines: 1,
                            style: t.titleLarge?.copyWith(
                              fontSize: 20,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: canProceed
                          ? () => context.push(
                              AppRoutes.configure(
                                product,
                                variantId: _variant?.id,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.tune, size: 18),
                      label: Text(
                        product.isCake ? 'Demander un devis' : 'Personnaliser',
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  QuantityStepper(
                    value: _quantity,
                    onChanged: (v) =>
                        setState(() => _quantity = v.clamp(1, 20)),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: canProceed && !_adding
                          ? () => _addToCart(product)
                          : null,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      // One line at any width: the label shrinks rather
                      // than splitting the amount in two.
                      child: RollingAmount(
                        value: _unitPrice(product) * _quantity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            !product.available
                                ? 'Indisponible'
                                : _adding
                                ? 'Ajout en cours…'
                                : 'Ajouter · ${Formatters.price(_unitPrice(product) * _quantity)}',
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// Options the customer can pick in the builder; empty when the kitchen
  /// has not detailed the composition.
  List<String> _ingredientsFor(Product p) => p.modifierGroups
      .expand((g) => g.options.where((o) => o.available).map((o) => o.label))
      .take(10)
      .toList();
}

/// The dish name in the top bar, shown only once the photo has collapsed.
class _CollapsedTitle extends StatelessWidget {
  const _CollapsedTitle(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    if (settings == null) return const SizedBox.shrink();
    final range = settings.maxExtent - settings.minExtent;
    final expanded = range <= 0
        ? 0.0
        : ((settings.currentExtent - settings.minExtent) / range).clamp(
            0.0,
            1.0,
          );
    final opacity = (1 - expanded * 5).clamp(0.0, 1.0);
    if (opacity == 0) return const SizedBox.shrink();
    // The page heading already names the dish for screen readers.
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity,
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// One variant as a full-width choice: what it is on the left, what it adds
/// to the price on the right.
class _VariantOption extends StatelessWidget {
  const _VariantOption({
    required this.variant,
    required this.selected,
    required this.onTap,
  });
  final ProductVariant variant;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final available = variant.available;
    return ChoiceTile(
      title: variant.label,
      selected: selected,
      enabled: available,
      onTap: onTap,
      trailing: Text(
        !available
            ? 'Épuisé'
            : variant.priceDelta == 0
            ? 'Inclus'
            : Formatters.priceDelta(variant.priceDelta),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: selected && available
              ? AppColors.action
              : AppColors.secondaryText,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primaryDark),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _GlassBackButton extends StatelessWidget {
  const _GlassBackButton();

  @override
  Widget build(BuildContext context) => _GlassIconButton(
    icon: Icons.adaptive.arrow_back,
    color: AppColors.text,
    label: 'Retour',
    onTap: () => context.canPop() ? context.pop() : context.go(AppRoutes.home),
  );
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.onTap,
    required this.label,
    this.color,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: AppColors.white,
          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              // A favourite being added or removed pops in place.
              child: AnimatedSwitcher(
                duration: AppMotion.base,
                switchInCurve: AppMotion.enter,
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: Icon(
                  icon,
                  key: ValueKey(icon),
                  size: 20,
                  color: color ?? AppColors.text,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
