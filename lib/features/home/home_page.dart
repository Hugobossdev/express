import '../../shared/widgets/data_notices.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/data/app_images.dart';
import '../../core/models/catalog_models.dart';
import '../../core/state/cart_controller.dart';
import '../../core/state/catalog_controller.dart';
import '../../core/state/order_controller.dart';
import '../../core/state/session_controller.dart';
import '../../core/utils/formatters.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
import '../../shared/widgets/motion.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';
import '../cart/quick_add_sheet.dart';
import '../orders/active_order_banner.dart';

/// Décode une image embarquée à sa taille d'affichage (comme `FoodImage`).
int _decodeWidth(BuildContext context, double width) =>
    (width * MediaQuery.devicePixelRatioOf(context)).round();

/// EX-08 Accueil
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final signedIn = context.select<SessionController, bool>(
      (s) => s.isAuthenticated,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      // On a tablet the whole home keeps one phone-like column, so the
      // banner, search and dish rows share the same edges.
      body: ReadableWidth(
        maxWidth: 600,
        child: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              RefreshIndicator.adaptive(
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
                            AppSpacing.m,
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
                            message:
                                catalog.error ?? 'Une erreur est survenue.',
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
                            if (catalog.products.any((p) => p.isFormula) ||
                                signedIn) ...[
                              _ComposeLinks(
                                budget: catalog.products.any(
                                  (p) => p.isFormula,
                                ),
                                saved: signedIn,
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
                              // The strip already reserves a second label line.
                              const SizedBox(height: AppSpacing.s),
                            ],
                            if (catalog.discover.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.m,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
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
                                        foregroundColor:
                                            AccessibleActions.action,
                                      ),
                                      child: const Text(
                                        'Consulter toute la carte',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const _UsualsSection(),
                            if (catalog.discover.isNotEmpty) ...[
                              EntranceItem(
                                index: 2,
                                child: _ProductCarousel(
                                  title: 'À découvrir',
                                  products: catalog.discover,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.l),
                            ] else
                              const SizedBox(height: AppSpacing.l),
                            if (catalog.products.any((p) => p.isCake)) ...[
                              const CakeBuilderCallout(),
                              const SizedBox(height: AppSpacing.l),
                            ],
                            const SizedBox(height: AppSpacing.xl),
                          ]),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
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
    final zone = session.zone;
    // The neighbourhood, short enough to read whole; the full address stays
    // in the zone sheet.
    final place = zone.orderable ? zone.name : 'À choisir';
    final promise = zone.orderable
        ? '${Formatters.price(zone.deliveryFee)}\u00A0·\u00A0~${zone.etaMinutes}\u00A0min'
        : 'Frais et délai selon ta zone';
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
              // Brand block of the reference design: orange bag mark, orange
              // name (22 px bold: large text, 3.3:1 on cream) and the slogan.
              Expanded(
                child: Semantics(
                  header: true,
                  label: 'Miadounou',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Image.asset(
                        AppImages.logoMark,
                        width: 48,
                        height: 48,
                        cacheWidth: _decodeWidth(context, 48),
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Miadounou',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: t.titleLarge?.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.brandRed,
                                height: 1.1,
                              ),
                            ),
                            Text(
                              'Bon goût, partout avec vous !',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: t.labelMedium?.copyWith(
                                color: AppColors.text,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s),
              // Where the order goes: it decides the menu, the fee and the
              // delay, so it stays one tap away.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.4,
                ),
                child: Semantics(
                  button: true,
                  label: zone.orderable
                      ? 'Livraison à $place, frais $promise. Changer la zone de livraison'
                      : 'Zone de livraison à choisir',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    onTap: () => _showZoneSheet(context),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  size: 20,
                                  color: AppColors.action,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    place,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: t.titleSmall?.copyWith(
                                      color: zone.orderable
                                          ? AppColors.text
                                          : AppColors.action,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 20,
                                  color: AppColors.text,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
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
              'Les frais et délais dépendent de ta zone.',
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
                      !z.orderable
                          ? Icons.schedule
                          : selected
                          ? Icons.check_circle
                          : Icons.circle_outlined,
                      color: selected
                          ? AppColors.primaryDeep
                          : AppColors.secondaryText,
                    ),
                    title: Text(z.name, style: t.titleSmall),
                    subtitle: Text(
                      z.orderable
                          ? '${Formatters.price(z.deliveryFee)} · ~${z.etaMinutes} min'
                          : 'Bientôt disponible',
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                    enabled: z.orderable,
                    onTap: z.orderable
                        ? () {
                            context.read<SessionController>().setZone(z);
                            context.read<CartController>().setZone(z);
                            Navigator.of(context).pop();
                          }
                        : null,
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

class _CategoryStrip extends StatelessWidget {
  const _CategoryStrip({required this.categories});
  final List<Category> categories;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        height: CategoryBubble.heightFor(context),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.m),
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

/// The home's lead: composing a meal, over the house chicken photo. One
/// page per composable dish (three at most); the dots show which one is on
/// screen while the photo stays put.
class _BuilderCallout extends StatefulWidget {
  const _BuilderCallout({required this.products});
  final List<Product> products;

  @override
  State<_BuilderCallout> createState() => _BuilderCalloutState();
}

// The banner photo's ratio, and where the bowl's rim starts across its width.
const _photoRatio = 1547 / 616;
const _bowlStart = 0.52;

class _BuilderCalloutState extends State<_BuilderCallout> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) => _pages.animateToPage(
    page,
    duration: AppMotion.base,
    curve: AppMotion.enter,
  );

  @override
  Widget build(BuildContext context) {
    final products = widget.products.take(3).toList();
    if (products.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: Container(
        height: 150 + 40 * scale,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: AppShadows.soft,
          color: AppColors.primaryDeep,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            // Never narrower than the banner, so no gap shows on either side.
            final photoW = math.max(box.maxHeight * _photoRatio, w);
            // The bowl starts at 60% and bleeds off the right edge; with
            // large text the column widens so the button label is never cut.
            final bowlAt = math.min(
              math.max(w * 0.6, 130 * scale + AppSpacing.m + AppSpacing.s),
              w * 0.75,
            );
            final left = (bowlAt - photoW * _bowlStart).clamp(w - photoW, 0.0);
            final bowl = left + photoW * _bowlStart;
            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: photoW,
                  child: Image.asset(
                    AppImages.composeBanner,
                    cacheWidth: _decodeWidth(context, photoW),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                // Solid deep orange under the whole text column (white at
                // 4.5:1), fading out over the bowl's rim.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primaryDeep,
                          AppColors.primaryDeep,
                          AppColors.primaryDeep.withValues(alpha: 0),
                        ],
                        stops: [
                          0,
                          (bowl - AppSpacing.s) / w,
                          (bowl + AppSpacing.m) / w,
                        ],
                      ),
                    ),
                  ),
                ),
                // Swipe is the only visual way between pages, so the pager
                // is also adjustable for screen readers (swipe up / down).
                Positioned.fill(
                  child: Semantics(
                    value: 'Plat ${_page + 1} sur ${products.length}',
                    increasedValue: _page + 1 < products.length
                        ? 'Plat ${_page + 2} sur ${products.length}'
                        : null,
                    decreasedValue: _page > 0
                        ? 'Plat $_page sur ${products.length}'
                        : null,
                    onIncrease: _page + 1 < products.length
                        ? () => _goTo(_page + 1)
                        : null,
                    onDecrease: _page > 0 ? () => _goTo(_page - 1) : null,
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: products.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (context, i) => _ComposePage(
                        product: products[i],
                        width: bowl - AppSpacing.m - AppSpacing.s,
                        // Room for the dots under the button.
                        bottom: products.length > 1 ? 26 : AppSpacing.m,
                      ),
                    ),
                  ),
                ),
                if (products.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < products.length; i++)
                            AnimatedContainer(
                              duration: AppMotion.base,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              width: i == _page ? 18 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: i == _page ? 1 : 0.55,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One page of the banner: the call to compose, the dish it opens.
class _ComposePage extends StatelessWidget {
  const _ComposePage({
    required this.product,
    required this.width,
    required this.bottom,
  });
  final Product product;
  final double width;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    void open() => context.push(AppRoutes.configure(product));
    return Stack(
      children: [
        Positioned(
          left: AppSpacing.m,
          top: AppSpacing.m,
          bottom: bottom,
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Compose ton repas',
                maxLines: 2,
                style: t.titleLarge?.copyWith(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              // The dish this page opens; the price is worked out as it
              // is composed.
              Text(
                product.name,
                // One line: with a two-line title at large text sizes, a
                // second line pushed the button out of the banner.
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                // Bold 14: white on #E94B00 (3.8:1) meets the large-text rule.
                style: t.bodySmall?.copyWith(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Semantics(
                button: true,
                label: 'Commander, composer ${product.name}',
                excludeSemantics: true,
                child: Material(
                  // White pill on the orange banner, label in the action ink.
                  color: AppColors.white,
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: open,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Commander',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.labelLarge?.copyWith(
                                  color: AppColors.action,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward,
                              size: 18,
                              color: AppColors.action,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Two other ways into a plate: from a budget, from a saved creation.
class _ComposeLinks extends StatelessWidget {
  const _ComposeLinks({required this.budget, required this.saved});
  final bool budget, saved;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
    child: Wrap(
      spacing: AppSpacing.s,
      runSpacing: AppSpacing.s,
      children: [
        if (budget)
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.budget),
            icon: const Icon(Icons.savings_outlined, size: 18),
            label: const Text('Mange selon ton budget'),
          ),
        if (saved)
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.compositions),
            icon: const Icon(Icons.bookmark_border, size: 18),
            label: const Text('Mes créations'),
          ),
      ],
    ),
  );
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
                  cacheWidth: _decodeWidth(context, 120),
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
                      color: AppColors.action,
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
                        const SizedBox(height: 4),
                        Text(
                          'Taille, parfum, décoration et message personnalisés.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Créer mon gâteau',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.labelLarge?.copyWith(
                                  color: AppColors.action,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.arrow_forward,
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
    this.actionLabel = 'Tout voir',
    this.onAction,
  });
  final String title;
  final List<Product> products;

  /// Replaces "Tout voir" → catalogue when set.
  final String actionLabel;
  final VoidCallback? onAction;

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
            actionLabel: actionLabel,
            onAction:
                onAction ??
                () => context.push(
                  '${AppRoutes.catalog}?titre=${Uri.encodeComponent(title)}',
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
              // The row title keeps the tag unique when a dish sits in two rows.
              heroTag: '$title-${products[i].id}',
              onTap: () => context.push(
                '${AppRoutes.product}/${products[i].id}',
                extra: '$title-${products[i].id}',
              ),
              onAdd: () => QuickAddSheet.show(context, products[i]),
              onFavorite: () => toggleFavoriteOrSignIn(context, products[i]),
            ),
          ),
        ),
      ],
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
          radius: AppRadius.xl,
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

/// A returning customer's own dishes: favourites still on this zone's menu,
/// and a way back to past orders. Hidden for guests and first-timers.
class _UsualsSection extends StatelessWidget {
  const _UsualsSection();

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<CatalogController>().favoriteProducts;
    final OrderController? orders;
    try {
      orders = Provider.of<OrderController>(context);
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final hasPast = orders.past.isNotEmpty;
    if (favorites.isEmpty && !hasPast) return const SizedBox.shrink();
    void reorder() => context.push(AppRoutes.reorder);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.l),
      child: favorites.isNotEmpty
          ? _ProductCarousel(
              title: 'Tes plats habituels',
              products: favorites,
              actionLabel: hasPast ? 'Recommander' : 'Tout voir',
              onAction: hasPast
                  ? reorder
                  : () => context.push(AppRoutes.favorites),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
              child: SectionHeader(
                title: 'Tes plats habituels',
                subtitle: 'Tes commandes passées',
                actionLabel: 'Recommander',
                onAction: reorder,
              ),
            ),
    );
  }
}
