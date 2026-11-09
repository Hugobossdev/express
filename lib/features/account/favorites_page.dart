import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-16 — Favoris.
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final favorites = catalog.favoriteProducts;
    final unavailable = catalog.unavailableFavoritesCount;
    final unavailableText = unavailable == 1
        ? '1 favori n’est pas disponible dans ta zone pour le moment.'
        : '$unavailable favoris ne sont pas disponibles dans ta zone pour le moment.';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Mes favoris'),
      ),
      body: favorites.isEmpty && unavailable > 0
          ? AppStateMessage(
              icon: Icons.location_off_outlined,
              title: 'Favoris indisponibles ici',
              message: '$unavailableText Change de zone pour les retrouver.',
              actionLabel: 'Explorer le menu',
              onAction: () => context.go(AppRoutes.explore),
            )
          : favorites.isEmpty
          ? AppStateMessage(
              icon: Icons.favorite_border,
              title: 'Aucun favori',
              message:
                  'Touche le cœur sur une fiche produit pour l\'ajouter ici.',
              actionLabel: 'Explorer le menu',
              onAction: () => context.go(AppRoutes.explore),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.m),
              itemCount: favorites.length + 1,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.s + 4),
              itemBuilder: (context, i) {
                if (i == favorites.length) {
                  return unavailable > 0
                      ? AppNotice(
                          icon: Icons.location_off_outlined,
                          message: unavailableText,
                        )
                      : const Center(child: DemoDataBadge());
                }
                final p = favorites[i];
                return ProductListCard(
                  product: p,
                  onTap: () => context.push('${AppRoutes.product}/${p.id}'),
                  onAdd: () => QuickAddSheet.show(context, p),
                );
              },
            ),
    );
  }
}
