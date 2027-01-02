import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// Les plats d'une cuisine, à ajouter ailleurs que dans le panier : un groupe ou un repas prévu.
class KitchenMenuPage extends StatelessWidget {
  const KitchenMenuPage({
    super.key,
    required this.header,
    required this.fallback,
  });
  final String header, fallback;

  @override
  Widget build(BuildContext context) {
    final menu = context.watch<CatalogController>();
    final t = Theme.of(context).textTheme;
    final rows = <Widget>[
      Text(header, style: t.bodyMedium),
      for (final category in menu.populatedCategories)
        if ([
              for (final product in menu.byCategory(category.id))
                if (product.available && !product.isCake) product,
            ]
            case final products when products.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.m),
            child: Semantics(
              header: true,
              child: Text(category.name, style: t.titleMedium),
            ),
          ),
          for (final product in products)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s),
              child: ProductListCard(
                product: product,
                onTap: () => QuickAddSheet.show(context, product),
                onAdd: () => QuickAddSheet.show(context, product),
              ),
            ),
        ],
      if (menu.products.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.m),
          child: AppNotice(
            message: 'Aucun plat disponible pour cette adresse.',
          ),
        ),
      if (menu.products.any((product) => product.isCake))
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.m),
          child: AppNotice(message: 'Les gâteaux se commandent à part.'),
        ),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppBackButton(fallback: fallback),
        title: const Text('Ajouter un plat'),
      ),
      body: switch (menu.state) {
        LoadState.error => AppStateMessage(
          icon: Icons.wifi_off,
          title: 'Menu indisponible',
          message: menu.error ?? 'Réessaie dans un instant.',
          actionLabel: 'Réessayer',
          onAction: menu.load,
        ),
        LoadState.ready => ListView.builder(
          padding: const EdgeInsets.all(AppSpacing.m),
          itemCount: rows.length,
          itemBuilder: (_, index) => rows[index],
        ),
        _ => const Padding(
          padding: EdgeInsets.all(AppSpacing.m),
          child: CatalogSkeleton(itemCount: 3),
        ),
      },
    );
  }
}
