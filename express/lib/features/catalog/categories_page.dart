import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/catalog_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../shared/widgets/brand_widgets.dart';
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Explorer la carte'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => context.push(AppRoutes.search),
          ),
          const SizedBox(width: 4),
        ],
      ),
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
          LoadState.ready when catalog.categories.isEmpty =>
            const AppStateMessage(
              icon: Icons.category_outlined,
              title: 'Aucune catégorie',
              message: 'La carte sera bientôt disponible dans ta zone.',
            ),
          LoadState.ready => ListView(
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
                style: t.titleLarge?.copyWith(fontSize: 19),
              ),
              const SizedBox(height: AppSpacing.s + 4),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: AppSpacing.m,
                  crossAxisSpacing: AppSpacing.m,
                  childAspectRatio: 1.05,
                ),
                itemCount: catalog.categories.length,
                itemBuilder: (context, i) {
                  final c = catalog.categories[i];
                  final count = catalog.byCategory(c.id).length;
                  return AppCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => context.push(
                      '${AppRoutes.catalog}?categorie=${c.id}&titre=${Uri.encodeComponent(c.name)}',
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: FoodImage(
                            asset: c.imageAsset,
                            width: double.infinity,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s + 2),
                        Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(fontSize: 14.5),
                        ),
                        Text(
                          '$count plat${count > 1 ? 's' : ''} · ${c.tagline}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.l),
              if (catalog.configurables.isNotEmpty)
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
                    onTap: () => context.push('${AppRoutes.product}/${p.id}'),
                    onAdd: () => QuickAddSheet.show(context, p),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              const CatalogDataBadge(),
            ],
          ),
        },
      ),
    );
  }
}

/// Tappable search bar reused outside the home page.
class HomeSearchFieldPlaceholder extends StatelessWidget {
  const HomeSearchFieldPlaceholder({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(AppRadius.md),
    child: InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.search, color: AppColors.secondaryText, size: 20),
            const SizedBox(width: AppSpacing.s + 2),
            Expanded(
              child: Text(
                'Rechercher dans la carte',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: AppColors.secondaryText),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
