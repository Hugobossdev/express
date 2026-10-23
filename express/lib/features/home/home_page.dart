import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/config/app_environment.dart';
import '../../core/models/catalog_models.dart';
import '../../core/repositories/repositories.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';
import '../cart/quick_add_sheet.dart';

/// EX-08 Accueil
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final cart = context.watch<CartController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () => context.read<CatalogController>().load(),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  const SliverToBoxAdapter(child: HomeTopBar()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.m,
                        AppSpacing.s,
                        AppSpacing.m,
                        0,
                      ),
                      child: HomeSearchField(
                        onTap: () => context.push(AppRoutes.search),
                      ),
                    ),
                  ),
                  if (catalog.state == LoadState.loading ||
                      catalog.state == LoadState.idle)
                    const SliverToBoxAdapter(child: _HomeSkeleton())
                  else if (catalog.state == LoadState.error)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppStateMessage(
                        icon: MockFailureSwitches.offline
                            ? Icons.wifi_off
                            : Icons.error_outline,
                        tone: AppStateTone.danger,
                        title: MockFailureSwitches.offline
                            ? 'Réseau indisponible'
                            : 'Impossible de charger le menu',
                        message: catalog.error ?? 'Une erreur est survenue.',
                        actionLabel: 'Réessayer',
                        onAction: () =>
                            context.read<CatalogController>().load(),
                      ),
                    )
                  else if (catalog.products.isEmpty)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppStateMessage(
                        icon: Icons.no_meals_outlined,
                        title: 'Catalogue vide',
                        message: 'Aucun produit à afficher pour le moment.',
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildListDelegate([
                        const SizedBox(height: AppSpacing.m),
                        const PromoBannerCarousel(),
                        const SizedBox(height: AppSpacing.l),
                        _CategoryStrip(categories: catalog.categories),
                        const SizedBox(height: AppSpacing.l),
                        _BuilderCallout(products: catalog.configurables),
                        const SizedBox(height: AppSpacing.l),
                        _ProductCarousel(
                          title: 'Populaires',
                          subtitle: 'Sélection du catalogue',
                          products: catalog.popular,
                        ),
                        const SizedBox(height: AppSpacing.l),
                        _ProductCarousel(
                          title: 'Nouveautés',
                          subtitle: 'Fraîchement ajoutés à la carte',
                          products: catalog.novelties,
                        ),
                        const SizedBox(height: AppSpacing.l),
                        for (final category in catalog.categories)
                          if (catalog.byCategory(category.id).isNotEmpty) ...[
                            _ProductCarousel(
                              title: category.name,
                              subtitle: category.tagline.isEmpty
                                  ? null
                                  : category.tagline,
                              products: catalog.byCategory(category.id),
                              categoryId: category.id,
                            ),
                            const SizedBox(height: AppSpacing.l),
                          ],
                        if (catalog.uncategorized.isNotEmpty) ...[
                          _ProductCarousel(
                            title: 'Autres produits',
                            products: catalog.uncategorized,
                          ),
                          const SizedBox(height: AppSpacing.l),
                        ],
                        const CakeBuilderCallout(),
                        const SizedBox(height: AppSpacing.l),
                        _ProductCarousel(
                          title: 'Préparations les plus rapides',
                          subtitle: 'Selon les temps de préparation indicatifs',
                          products: catalog.recommended,
                        ),
                        const SizedBox(height: AppSpacing.l),
                        _BestSellerList(products: catalog.bestSellers),
                        const SizedBox(height: AppSpacing.l),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.m,
                          ),
                          child: DemoDataBadge(
                            label: AppEnvironment.useDemoData
                                ? 'Catalogue, prix et délais : données de démonstration'
                                : 'Catalogue chargé depuis le backend',
                          ),
                        ),
                        SizedBox(height: cart.isEmpty ? AppSpacing.xl : 110),
                      ]),
                    ),
                ],
              ),
            ),
            if (!cart.isEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: FloatingCartBar(cart: cart),
              ),
          ],
        ),
      ),
    );
  }
}

/// Top bar: brand + delivery location + zone switch + cart shortcut.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final address = session.selectedAddress;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s + 4,
        AppSpacing.m,
        0,
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: BrandLogo(size: 40, showTagline: true, compact: true),
              ),
              _CircleIconButton(
                icon: Icons.notifications_none_rounded,
                onTap: () => context.push(AppRoutes.notifications),
              ),
              const SizedBox(width: AppSpacing.s),
              _CircleIconButton(
                icon: Icons.support_agent_outlined,
                onTap: () => context.push(AppRoutes.helpCenter),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Material(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => _showZoneSheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.s + 2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Livraison à',
                            style: t.labelSmall?.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                          Text(
                            address?.shortText ??
                                (session.zone.id.isEmpty
                                    ? 'Choisir une zone'
                                    : '${session.zone.name}, ${session.zone.city}'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.titleSmall?.copyWith(fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        children: [
                          Text(
                            'Changer',
                            style: t.labelSmall?.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: AppColors.primaryDark,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static void _showZoneSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => const ZoneSwitchSheet(),
    );
  }
}

class ZoneSwitchSheet extends StatelessWidget {
  const ZoneSwitchSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (session.zonesLoading) const LinearProgressIndicator(),
            if (session.allZones.isEmpty) ...[
              Text(session.zonesError ?? 'Aucune zone disponible.'),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push(AppRoutes.zone);
                },
                child: const Text('Charger les zones'),
              ),
            ],
            Text('Zone de livraison', style: t.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Les frais et délais s\'adaptent automatiquement.',
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: AppSpacing.m),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView(
                shrinkWrap: true,
                children: session.allZones.map((z) {
                  final selected = z.id == session.zone.id;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selected ? Icons.check_circle : Icons.circle_outlined,
                      color: selected
                          ? AppColors.primary
                          : AppColors.secondaryText,
                    ),
                    title: Text(z.name, style: t.titleSmall),
                    subtitle: Text(
                      z.served
                          ? '${Formatters.price(z.deliveryFee)} · ~${z.etaMinutes} min'
                          : 'Non desservie',
                      style: t.bodySmall?.copyWith(
                        color: z.served
                            ? AppColors.secondaryText
                            : AppColors.danger,
                      ),
                    ),
                    onTap: () {
                      context.read<SessionController>().setZone(z);
                      context.read<CartController>().setZone(z);
                      Navigator.of(context).pop();
                      if (!z.served) {
                        context.push(
                          '${AppRoutes.zoneUnavailable}?zone=${Uri.encodeComponent(z.name)}',
                        );
                      }
                    },
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                context.push(AppRoutes.addresses);
              },
              icon: const Icon(Icons.home_work_outlined, size: 18),
              label: const Text('Gérer mes adresses'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    shape: CircleBorder(side: const BorderSide(color: AppColors.border)),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: SizedBox(
        width: 42,
        height: 42,
        child: Icon(icon, size: 20, color: AppColors.text),
      ),
    ),
  );
}

class HomeSearchField extends StatelessWidget {
  const HomeSearchField({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(AppRadius.md),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: AppColors.secondaryText),
            const SizedBox(width: AppSpacing.s + 2),
            Expanded(
              child: Text(
                'Rechercher un plat, une base, une sauce…',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.secondaryText),
              ),
            ),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.tune, size: 18, color: AppColors.primary),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Editorial promotional banner carousel.
class PromoBannerCarousel extends StatefulWidget {
  const PromoBannerCarousel({super.key});

  @override
  State<PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<PromoBannerCarousel> {
  final PageController _controller = PageController(viewportFraction: 0.92);
  int _index = 0;

  List<_Promo> get _promos => AppEnvironment.useDemoData
      ? _demoPromos
      : const [
          _Promo(
            title: 'Découvre notre carte',
            body: 'Consulte les plats et compose ton repas.',
            cta: 'Voir la carte',
            image: AppImages.spread,
            route: AppRoutes.catalog,
          ),
        ];

  static const List<_Promo> _demoPromos = [
    _Promo(
      title: 'Compose ton bol signature',
      body: 'Base, protéine, sauces : à partir de 3 500 FCFA',
      cta: 'Ouvrir le Food Builder',
      image: AppImages.jollof,
      route: '${AppRoutes.builder}/p_bowl_signature',
    ),
    _Promo(
      title: 'Livraison offerte sur le Plateau',
      body: 'Avec le code démo LIVRAISON0',
      cta: 'Voir la carte',
      image: AppImages.spread,
      route: AppRoutes.catalog,
    ),
    _Promo(
      title: 'Burger Express revisité',
      body: 'Nouveau pain brioché, double steak disponible',
      cta: 'Composer mon burger',
      image: AppImages.burger,
      route: '${AppRoutes.builder}/p_burger_express',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (!AppEnvironment.useDemoData) {
      final promo = _promos.first;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
        child: AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(promo.title, style: t.titleLarge),
              const SizedBox(height: AppSpacing.s),
              Text(promo.body, style: t.bodyMedium),
              const SizedBox(height: AppSpacing.m),
              TextButton(
                onPressed: () => context.push(promo.route),
                child: Text(promo.cta),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: 182,
          child: PageView.builder(
            controller: _controller,
            itemCount: _promos.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) {
              final p = _promos[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: () => context.push(p.route),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      color: AppColors.ink,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: FractionallySizedBox(
                            widthFactor: 0.52,
                            child: Image.asset(
                              p.image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  Container(color: AppColors.surfaceSoft),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FractionallySizedBox(
                            widthFactor: 0.6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.ink,
                                    AppColors.ink.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.m + 2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 200,
                                child: Text(
                                  p.title,
                                  style: t.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontSize: 21,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: 190,
                                child: Text(
                                  p.body,
                                  style: t.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.m),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  p.cta,
                                  style: t.labelMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSpacing.s + 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _promos.length,
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _index ? 22 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: i == _index ? AppColors.primary : AppColors.border,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Promo {
  final String title;
  final String body;
  final String cta;
  final String image;
  final String route;
  const _Promo({
    required this.title,
    required this.body,
    required this.cta,
    required this.image,
    required this.route,
  });
}

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.categories});
  final List<Category> categories;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
        child: SectionHeader(
          title: 'Catégories',
          actionLabel: 'Tout voir',
          onAction: () => context.go(AppRoutes.explore),
        ),
      ),
      const SizedBox(height: AppSpacing.s),
      SizedBox(
        height: 112,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s + 4),
          itemBuilder: (context, i) => CategoryBubble(
            category: categories[i],
            onTap: () => context.push(
              '${AppRoutes.catalog}?categorie=${Uri.encodeQueryComponent(categories[i].id)}&titre=${Uri.encodeComponent(categories[i].name)}',
            ),
          ),
        ),
      ),
    ],
  );
}

class _BuilderCallout extends StatelessWidget {
  const _BuilderCallout({required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.m + 2),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.surfaceSoft, Color(0xFFFFE6D8)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                      Text('Compose ton repas', style: t.titleMedium),
                      Text(
                        'Prix recalculé à chaque choix',
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: products.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.s),
                itemBuilder: (context, i) {
                  final p = products[i];
                  return ActionChip(
                    backgroundColor: AppColors.white,
                    side: const BorderSide(color: AppColors.border),
                    avatar: ClipOval(
                      child: Image.asset(
                        p.imageAsset,
                        width: 24,
                        height: 24,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.restaurant,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    label: Text(p.name),
                    onPressed: () =>
                        context.push('${AppRoutes.builder}/${p.id}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Entry point to the cake configurator.
class CakeBuilderCallout extends StatelessWidget {
  const CakeBuilderCallout({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => context.push(AppRoutes.cakeBuilder),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Image.asset(
                  AppImages.cake,
                  width: 112,
                  height: 112,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 112,
                    height: 112,
                    color: AppColors.surfaceSoft,
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.m),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Gâteau sur mesure', style: t.titleMedium),
                        const SizedBox(height: 3),
                        Text(
                          'Taille, parfum, décoration et message personnalisés.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s + 2),
                        Row(
                          children: [
                            Text(
                              'Ouvrir le Cake Builder',
                              style: t.labelMedium?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCarousel extends StatelessWidget {
  const _ProductCarousel({
    required this.title,
    required this.products,
    this.subtitle,
    this.categoryId,
  });
  final String title;
  final String? subtitle;
  final String? categoryId;
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          child: SectionHeader(
            title: title,
            subtitle: subtitle,
            actionLabel: categoryId == null ? null : 'Voir tout',
            onAction: categoryId == null
                ? null
                : () => context.push(
                    '${AppRoutes.catalog}?categorie=${Uri.encodeQueryComponent(categoryId!)}&titre=${Uri.encodeQueryComponent(title)}',
                  ),
          ),
        ),
        const SizedBox(height: AppSpacing.s + 4),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
            itemCount: products.length,
            separatorBuilder: (_, __) =>
                const SizedBox(width: AppSpacing.s + 4),
            itemBuilder: (context, i) => ProductTile(
              product: products[i],
              onTap: () =>
                  context.push('${AppRoutes.product}/${products[i].id}'),
              onAdd: () => QuickAddSheet.show(context, products[i]),
            ),
          ),
        ),
      ],
    );
  }
}

class _BestSellerList extends StatelessWidget {
  const _BestSellerList({required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(
            title: 'Best-sellers',
            subtitle: 'Les valeurs sûres de la maison',
          ),
          const SizedBox(height: AppSpacing.s + 4),
          ...products.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
              child: ProductListCard(
                product: p,
                onTap: () => context.push('${AppRoutes.product}/${p.id}'),
                onAdd: () => QuickAddSheet.show(context, p),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating cart state shown above the bottom navigation bar.
class FloatingCartBar extends StatelessWidget {
  const FloatingCartBar({super.key, required this.cart});
  final CartController cart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(AppRadius.md),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => context.go(AppRoutes.cart),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadows.raised,
            color: AppColors.primary,
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '${cart.count}',
                  style: t.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Voir mon panier',
                  style: t.titleSmall?.copyWith(
                    color: Colors.white,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                Formatters.price(cart.quote.subtotal),
                style: t.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonBox(
          width: double.infinity,
          height: 182,
          radius: AppRadius.lg,
        ),
        const SizedBox(height: AppSpacing.l),
        Row(
          children: List.generate(
            4,
            (i) => const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Column(
                children: [
                  SkeletonBox(width: 64, height: 64, radius: 40),
                  SizedBox(height: 8),
                  SkeletonBox(width: 50, height: 10),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.l),
        const CatalogSkeleton(itemCount: 3),
      ],
    ),
  );
}
