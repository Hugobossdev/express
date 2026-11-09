import '../../shared/widgets/data_notices.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/config/app_environment.dart';
import '../../core/models/catalog_models.dart';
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
import '../orders/active_order_banner.dart';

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
                  const SliverToBoxAdapter(child: ActiveOrderBanner()),
                  if (catalog.state == LoadState.loading &&
                      catalog.products.isEmpty)
                    const SliverToBoxAdapter(child: _HomeSkeleton())
                  else if (catalog.state == LoadState.error &&
                      catalog.products.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: AppStateMessage(
                        icon: Icons.wifi_off,
                        tone: AppStateTone.danger,
                        title: 'Impossible de charger le menu',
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
                        title: 'Aucune offre pour cette zone',
                        message: 'Aucun plat n\'est disponible dans ta zone pour le moment.',
                      ),
                    )
                  else
                    SliverList(
                      delegate: SliverChildListDelegate([
                        const CatalogFreshnessNotice(),
                        const SizedBox(height: AppSpacing.m),
                        _CategoryStrip(categories: catalog.populatedCategories),
                        const SizedBox(height: AppSpacing.l),
                        _BuilderCallout(products: catalog.configurables),
                        const SizedBox(height: AppSpacing.l),
                        if (catalog.discover.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.m,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const AppNotice(
                                  icon: Icons.restaurant_menu,
                                  title: 'Aucun plat disponible pour le moment',
                                  foregroundColor: AccessibleActions.action,
                                  message: 'La carte reste consultable. La disponibilité est indiquée sur chaque plat.',
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push(AppRoutes.catalog),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AccessibleActions.action,
                                  ),
                                  child: const Text('Consulter toute la carte'),
                                ),
                              ],
                            ),
                          ),
                        _ProductCarousel(
                          title: 'À découvrir',
                          subtitle: 'Des plats disponibles à la carte',
                          products: catalog.discover,
                        ),
                        const SizedBox(height: AppSpacing.l),
                        for (final category in catalog.populatedCategories) ...[
                          _ProductCarousel(
                            title: category.name,
                            subtitle: category.tagline,
                            products: catalog.byCategory(category.id),
                          ),
                          const SizedBox(height: AppSpacing.l),
                        ],
                        if (catalog.products.any((p) => p.isCake))
                          const CakeBuilderCallout(),
                        const SizedBox(height: AppSpacing.l),
                        _ProductCarousel(
                          title: 'Prêts rapidement',
                          subtitle: 'Classés par temps de préparation',
                          products: catalog.recommended,
                        ),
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
          if (session.zonesError != null) ...[
            const AppNotice(
              tone: AppNoticeTone.warning,
              message:
                  'Zones non actualisées. La livraison doit être revérifiée.',
            ),
            TextButton(
              onPressed: session.loadZones,
              child: const Text('Actualiser les zones'),
            ),
          ],
          Row(
            children: [
              const Expanded(
                child: BrandLogo(size: 40, showTagline: true, compact: true),
              ),
              _CircleIconButton(
                icon: Icons.notifications_none_rounded,
                label: 'Notifications',
                onTap: () => context.push(AppRoutes.notifications),
              ),
              const SizedBox(width: AppSpacing.s),
              _CircleIconButton(
                icon: Icons.support_agent_outlined,
                label: 'Aide et support',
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
                                [
                                  session.zone.name,
                                  session.zone.city,
                                ].where((part) => part.isNotEmpty).join(', '),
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
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    required this.label,
  });
  final IconData icon;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.white,
        shape: CircleBorder(side: const BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 20, color: AppColors.text),
          ),
        ),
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
              child: const Icon(Icons.tune, size: 18, color: AppColors.ink),
            ),
          ],
        ),
      ),
    ),
  );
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
              '${AppRoutes.catalog}?categorie=${categories[i].id}&titre=${Uri.encodeComponent(categories[i].name)}',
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
                      child: FoodImage(
                        asset: p.imageAsset,
                        width: 24,
                        height: 24,
                      ),
                    ),
                    label: Text(p.name),
                    onPressed: () => context.push(AppRoutes.configure(p)),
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
                                color: AppColors.action,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: AppColors.action,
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
  });
  final String title;
  final String? subtitle;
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
            actionLabel: 'Voir tout',
            onAction: () => context.push(
              '${AppRoutes.catalog}?titre=${Uri.encodeComponent(title)}',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s + 4),
        SizedBox(
          height: 252 + 48 * MediaQuery.textScalerOf(context).scale(1),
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

class FloatingCartBar extends StatelessWidget {
  const FloatingCartBar({super.key, required this.cart});
  final CartController cart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: AppColors.action,
      borderRadius: BorderRadius.circular(AppRadius.md),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => context.go(AppRoutes.cart),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadows.raised,
            color: AppColors.action,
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
