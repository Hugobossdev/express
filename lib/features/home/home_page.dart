import '../../shared/widgets/data_notices.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/models/catalog_models.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/motion.dart';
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
              // The menu arrives once, section after section; a refresh
              // replaces it in place without replaying the entrance.
              child: EntranceGroup(
                trigger: catalog.products.isEmpty,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    const SliverToBoxAdapter(child: HomeTopBar()),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.m,
                          AppSpacing.m - 2,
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
                          if (catalog.configurables.isNotEmpty) ...[
                            EntranceItem(
                              index: 0,
                              child: _BuilderCallout(
                                products: catalog.configurables,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.l),
                          ],
                          if (catalog.populatedCategories.isNotEmpty) ...[
                            EntranceItem(
                              index: 1,
                              child: _CategoryStrip(
                                categories: catalog.populatedCategories,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.l),
                          ],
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
                                    title:
                                        'Aucun plat disponible pour le moment',
                                    foregroundColor: AccessibleActions.action,
                                    message: 'La carte reste consultable. La disponibilité est indiquée sur chaque plat.',
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        context.push(AppRoutes.catalog),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AccessibleActions.action,
                                    ),
                                    child: const Text(
                                      'Consulter toute la carte',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (catalog.discover.isNotEmpty) ...[
                            EntranceItem(
                              index: 2,
                              child: _ProductCarousel(
                                title: 'À découvrir',
                                subtitle: 'Des plats disponibles à la carte',
                                products: catalog.discover,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.l),
                          ] else
                            const SizedBox(height: AppSpacing.l),
                          for (final category in catalog.populatedCategories)
                            if (catalog.byCategory(category.id).isNotEmpty) ...[
                              _ProductCarousel(
                                title: category.name,
                                subtitle: category.tagline,
                                products: catalog.byCategory(category.id),
                                categoryId: category.id,
                              ),
                              const SizedBox(height: AppSpacing.l),
                            ],
                          if (catalog.products.any((p) => p.isCake)) ...[
                            const CakeBuilderCallout(),
                            const SizedBox(height: AppSpacing.l),
                          ],
                          if (catalog.recommended.isNotEmpty) ...[
                            _ProductCarousel(
                              title: 'Prêts rapidement',
                              subtitle: 'Classés par temps de préparation',
                              products: catalog.recommended,
                            ),
                            const SizedBox(height: AppSpacing.l),
                          ],
                          SizedBox(height: cart.isEmpty ? AppSpacing.xl : 110),
                        ]),
                      ),
                  ],
                ),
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

/// Top bar: where the order goes (tap to change), then notifications and
/// help. The address leads because it decides the menu, the fee and the
/// delay.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final address = session.selectedAddress;
    final place =
        address?.shortText ??
        [
          session.zone.name,
          session.zone.city,
        ].where((part) => part.isNotEmpty).join(', ');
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
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Livraison à $place. Changer la zone de livraison',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    onTap: () => _showZoneSheet(context),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.local_fire_department_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s + 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Livraison à',
                                  style: t.labelMedium?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        place,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 22,
                                      color: AppColors.action,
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
                ),
              ),
              const SizedBox(width: AppSpacing.s),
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
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Rechercher un plat, une base, une sauce',
    excludeSemantics: true,
    child: Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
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
              ],
            ),
          ),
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
        height: CategoryBubble.heightFor(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s),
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

/// The home's lead: composing a meal, shown with the first composable dish.
/// The photo opens that dish; the chips underneath open the others.
class _BuilderCallout extends StatelessWidget {
  const _BuilderCallout({required this.products});
  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final lead = products.first;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: Material(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg + 4),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: 'Compose ton repas : ${lead.name}',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => context.push(AppRoutes.configure(lead)),
                child: Stack(
                  children: [
                    FoodImage(
                      asset: lead.imageAsset,
                      width: MediaQuery.sizeOf(context).width,
                      height: 164,
                      radius: 0,
                    ),
                    // Legibility scrim under the two lines of text.
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.2, 0.58, 1],
                            colors: [
                              AppColors.text.withValues(alpha: 0),
                              AppColors.text.withValues(alpha: 0.72),
                              AppColors.text.withValues(alpha: 0.9),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: AppSpacing.m,
                      right: AppSpacing.m,
                      bottom: 14,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Compose ton repas',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleLarge?.copyWith(
                                    color: Colors.white,
                                    fontSize: 22,
                                  ),
                                ),
                                Text(
                                  'Prix recalculé à chaque choix',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.bodySmall?.copyWith(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.s),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.white,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 20,
                              color: AppColors.action,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: products.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.s),
                itemBuilder: (context, i) {
                  final p = products[i];
                  return Center(
                    child: ActionChip(
                      backgroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.border),
                      avatar: FoodImage(
                        asset: p.imageAsset,
                        width: 24,
                        height: 24,
                        radius: 24,
                      ),
                      label: Text(p.name),
                      onPressed: () => context.push(AppRoutes.configure(p)),
                    ),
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
      child: PressableScale(
        child: Material(
          color: AppColors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: const BorderSide(color: AppColors.border),
          ),
          child: InkWell(
            onTap: () => context.push(AppRoutes.cakeBuilder),
            child: Row(
              children: [
                Image.asset(
                  AppImages.cake,
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                  errorBuilder: (_, __, ___) => Container(
                    width: 120,
                    height: 120,
                    color: AppColors.surfaceSoft,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.cake_outlined,
                      size: 36,
                      color: AppColors.primary,
                    ),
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
                            Flexible(
                              child: Text(
                                'Créer mon gâteau',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.labelLarge?.copyWith(
                                  color: AppColors.action,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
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
    this.categoryId,
  });
  final String title;
  final String? subtitle;
  final List<Product> products;

  /// When set, "Voir tout" opens the catalogue filtered on this category.
  final String? categoryId;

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
              categoryId == null
                  ? '${AppRoutes.catalog}?titre=${Uri.encodeComponent(title)}'
                  : '${AppRoutes.catalog}?categorie=$categoryId&titre=${Uri.encodeComponent(title)}',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s + 4),
        SizedBox(
          height: ProductTile.heightFor(context, products),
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
          height: 228,
          radius: AppRadius.lg + 4,
        ),
        const SizedBox(height: AppSpacing.l),
        const SkeletonBox(width: 120, height: 18),
        const SizedBox(height: AppSpacing.m),
        Row(
          children: List.generate(
            4,
            (i) => const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Column(
                children: [
                  SkeletonBox(width: 72, height: 72, radius: 40),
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
