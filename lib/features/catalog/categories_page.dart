import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/catalog_models.dart';
import '../../core/state/catalog_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/motion.dart';
import '../../shared/widgets/product_widgets.dart';
import '../../theme.dart';
import '../cart/quick_add_sheet.dart';

/// EX-09 Catégories (onglet Explorer)
class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final t = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Explorer la carte')),
      body: SafeArea(
        top: false,
        child: switch (catalog.state) {
          LoadState.loading || LoadState.idle => const Padding(
            padding: EdgeInsets.all(AppSpacing.m),
            child: CatalogSkeleton(itemCount: 4),
          ),
          LoadState.error => AppStateMessage(
            icon: Icons.error_outline,
            tone: AppStateTone.danger,
            title: 'Catalogue indisponible',
            message: catalog.error ?? 'Erreur inconnue.',
            actionLabel: 'Réessayer',
            onAction: () => context.read<CatalogController>().load(),
          ),
          LoadState.ready when catalog.populatedCategories.isEmpty =>
            const AppStateMessage(
              icon: Icons.category_outlined,
              title: 'Aucune catégorie',
              message: 'La carte sera bientôt disponible dans ta zone.',
            ),
          LoadState.ready => EntranceGroup(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                0,
                AppSpacing.m,
                AppSpacing.xl,
              ),
              children: [
                HomeSearchFieldPlaceholder(
                  onTap: () => context.push(AppRoutes.search),
                ),
                const SizedBox(height: AppSpacing.l),
                Text(
                  'Toutes les catégories',
                  style: t.titleLarge?.copyWith(fontSize: 20),
                ),
                const SizedBox(height: AppSpacing.s + 4),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: width >= 600 ? 3 : 2,
                    mainAxisSpacing: AppSpacing.s + 4,
                    crossAxisSpacing: AppSpacing.s + 4,
                    childAspectRatio: 1.08,
                  ),
                  itemCount: catalog.populatedCategories.length,
                  itemBuilder: (context, i) {
                    final c = catalog.populatedCategories[i];
                    return EntranceItem(
                      index: i,
                      child: _CategoryTile(
                        category: c,
                        count: catalog.byCategory(c.id).length,
                      ),
                    );
                  },
                ),
                if (catalog.configurables.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.l),
                  const SectionHeader(
                    title: 'À composer soi-même',
                    subtitle: 'Nos produits configurables',
                  ),
                  const SizedBox(height: AppSpacing.s + 4),
                  ...catalog.configurables.map(
                    (p) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                      child: ProductListCard(
                        product: p,
                        onTap: () =>
                            context.push('${AppRoutes.product}/${p.id}'),
                        onAdd: () => QuickAddSheet.show(context, p),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        },
      ),
    );
  }
}

/// A category as a full photo with its name and number of dishes on it.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count});
  final Category category;
  final int count;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dishes = '$count plat${count > 1 ? 's' : ''}';
    return PressableScale(
      child: Semantics(
        button: true,
        label: [
          category.name,
          dishes,
          if (category.tagline.isNotEmpty) category.tagline,
        ].join(', '),
        excludeSemantics: true,
        child: Material(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push(
              '${AppRoutes.catalog}?categorie=${category.id}&titre=${Uri.encodeComponent(category.name)}',
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FoodImage(
                  asset: category.imageAsset,
                  width: MediaQuery.sizeOf(context).width / 2,
                  radius: 0,
                ),
                // Legibility scrim under the name and the count.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.38, 0.68, 1],
                      colors: [
                        AppColors.text.withValues(alpha: 0),
                        AppColors.text.withValues(alpha: 0.7),
                        AppColors.text.withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        category.tagline.isEmpty
                            ? dishes
                            : '$dishes · ${category.tagline}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: Colors.white),
                      ),
                    ],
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

/// Tappable search bar reused outside the home page.
class HomeSearchFieldPlaceholder extends StatelessWidget {
  const HomeSearchFieldPlaceholder({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Rechercher dans la carte',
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
                    'Rechercher dans la carte',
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
