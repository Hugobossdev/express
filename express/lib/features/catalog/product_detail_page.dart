import '../../shared/widgets/data_notices.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-12 / EX-13 — Fiche produit détaillée avec variantes.
class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({super.key, required this.productId});
  final String productId;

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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Ajout non confirmé : $e')));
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
        persist: false,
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: CatalogFreshnessNotice()),
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppColors.white,
            surfaceTintColor: Colors.transparent,
            leading: const _GlassBackButton(),
            actions: [
              _GlassIconButton(
                icon: isFavorite ? Icons.favorite : Icons.favorite_border,
                color: isFavorite ? AppColors.primary : AppColors.text,
                onTap: () {
                  final session = context.read<SessionController>();
                  if (!AppEnvironment.useDemoData && !session.isAuthenticated) {
                    session.returnLocation =
                        '${AppRoutes.product}/${product.id}';
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Connecte-toi pour retrouver tes favoris. Ton panier est conservé.',
                        ),
                      ),
                    );
                    context.push(AppRoutes.login);
                    return;
                  }
                  context.read<CatalogController>().toggleFavorite(product.id);
                },
              ),
              const SizedBox(width: AppSpacing.s),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  FoodImage(asset: product.imageAsset, radius: 0),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      height: 110,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            AppColors.ink.withValues(alpha: 0.55),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!product.available)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink.withValues(alpha: 0.82),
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
                AppSpacing.m,
                AppSpacing.m,
                150,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          style: t.headlineSmall?.copyWith(fontSize: 24),
                        ),
                      ),
                      if (product.badge != ProductBadge.none)
                        ProductBadgeChip(badge: product.badge),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    product.shortDescription,
                    style: t.bodyMedium?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  Wrap(
                    spacing: AppSpacing.s,
                    runSpacing: AppSpacing.s,
                    children: [
                      _MetaPill(
                        icon: Icons.schedule,
                        label: '${product.prepMinutes} min',
                      ),
                      _MetaPill(
                        icon: product.configurable
                            ? Icons.tune
                            : Icons.restaurant_menu,
                        label: product.configurable
                            ? 'Composable'
                            : 'Plat à la carte',
                      ),
                      _MetaPill(
                        icon: Icons.local_fire_department_outlined,
                        label: 'Préparation : ${product.prepMinutes} min',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.l),
                  Text('Description', style: t.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    product.description,
                    style: t.bodyMedium?.copyWith(height: 1.5),
                  ),
                  if (product.configurable) ...[
                    const SizedBox(height: AppSpacing.l),
                    AppCard(
                      color: AppColors.surfaceSoft,
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: Colors.white,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.m - 2),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Personnalisable', style: t.titleSmall),
                                Text(
                                  'Choisis base, protéine, sauces et suppléments.',
                                  style: t.bodySmall?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (product.variants.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.l),
                    Text('Variantes', style: t.titleMedium),
                    const SizedBox(height: AppSpacing.s),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: product.variants.map((v) {
                        final selected = _variant?.id == v.id;
                        return ChoiceChip(
                          label: Text(
                            v.priceDelta == 0
                                ? v.label
                                : '${v.label} · ${Formatters.priceDelta(v.priceDelta)}',
                          ),
                          selected: selected,
                          onSelected: v.available
                              ? (_) => setState(() => _variant = v)
                              : null,
                          labelStyle: t.labelLarge?.copyWith(
                            color: !v.available
                                ? AppColors.secondaryText
                                : (selected ? Colors.white : AppColors.text),
                          ),
                          disabledColor: AppColors.surfaceSoft,
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.l),
                  if (product.variants.isNotEmpty && _variant == null)
                    const AppNotice(
                      title: 'Variantes indisponibles',
                      message: 'Toutes les variantes sont momentanément épuisées. Réessaie plus tard.',
                      tone: AppNoticeTone.warning,
                    ),
                  if (product.imageAsset.isEmpty)
                    const Text('Photo du plat à venir.'),
                  Text('Personnalisation proposée', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.s),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _ingredientsFor(product)
                        .map(
                          (i) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(i, style: t.labelMedium),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  if (product.portion?.isNotEmpty == true)
                    Text('Portion : ${product.portion}'),
                  ProvenanceNotice(provenance: product.provenance),
                  AppNotice(
                    title: 'Allergènes à confirmer',
                    tone: AppNoticeTone.warning,
                    icon: Icons.warning_amber_rounded,
                    message: product.allergens.isEmpty
                        ? 'Informations sur les allergènes non renseignées. Demandez confirmation à la cuisine avant de commander. La présence de traces ne peut pas être exclue.'
                        : 'Informations déclarées : ${product.allergens.join(', ')}. À confirmer auprès de la cuisine avant commande. Préparé dans une cuisine partagée : la présence de traces ne peut pas être exclue.',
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
                  const SizedBox(height: AppSpacing.l),
                  const Center(child: CatalogDataBadge()),
                ],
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
                          style: t.labelSmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        Text(
                          Formatters.price(product.basePrice),
                          style: t.titleLarge?.copyWith(fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed:
                          product.available &&
                              catalog.canOrder &&
                              (product.variants.isEmpty || _variant != null)
                          ? () => context.push(
                              AppRoutes.configure(
                                product,
                                variantId: _variant?.id,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.tune_rounded, size: 19),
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
                      onPressed:
                          product.available &&
                              catalog.canOrder &&
                              (product.variants.isEmpty || _variant != null) &&
                              !_adding
                          ? () => _addToCart(product)
                          : null,
                      child: Text(
                        product.available
                            ? 'Ajouter · ${Formatters.price(_unitPrice(product) * _quantity)}'
                            : 'Indisponible',
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  List<String> _ingredientsFor(Product p) {
    if (p.modifierGroups.isNotEmpty) {
      return p.modifierGroups
          .expand(
            (g) => g.options.where((o) => o.available).map((o) => o.label),
          )
          .take(10)
          .toList();
    }
    return ['Composition détaillée à confirmer par la cuisine'];
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: AppColors.surfaceSoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.primaryDark),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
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
    icon: Icons.arrow_back_rounded,
    color: AppColors.text,
    onTap: () => context.canPop() ? context.pop() : context.go(AppRoutes.home),
  );
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.onTap, this.color});
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(6),
    child: Material(
      color: AppColors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, size: 20, color: color ?? AppColors.text),
        ),
      ),
    ),
  );
}
