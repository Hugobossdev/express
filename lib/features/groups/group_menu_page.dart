import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

import 'group_scope.dart';

/// Les plats de la cuisine du groupe, pour y ajouter les siens.
class GroupMenuPage extends StatelessWidget {
  const GroupMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    final group = context.watch<GroupController>().group;
    if (group == null) return const GroupPlaceholder();
    if (group.status != GroupStatus.open) return _AddsOver(group: group);
    final menu = context.watch<CatalogController>();
    final t = Theme.of(context).textTheme;
    final rows = <Widget>[
      Text('${group.name} · ${group.kitchenName}', style: t.bodyMedium),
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
      if (menu.products.any((product) => product.isCake))
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.m),
          child: AppNotice(message: 'Les gâteaux se commandent à part.'),
        ),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppBackButton(fallback: '${AppRoutes.group}/${group.id}'),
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

/// Un plat du groupe à composer, ou [lineId], une de ses propres lignes.
class GroupDishPage extends StatefulWidget {
  const GroupDishPage({super.key, required this.productId, this.lineId});
  final String productId;
  final String? lineId;
  @override
  State<GroupDishPage> createState() => _GroupDishPageState();
}

class _GroupDishPageState extends State<GroupDishPage> {
  /// Ouvert à temps : un verrouillage ensuite n'efface pas les choix en cours.
  bool _opened = false;

  @override
  Widget build(BuildContext context) {
    final group = context.watch<GroupController>().group;
    if (group == null) return const GroupPlaceholder();
    _opened |= group.status == GroupStatus.open;
    return _opened
        ? FoodBuilderPage(
            productId: widget.productId,
            groupLineId: widget.lineId,
          )
        : _AddsOver(group: group);
  }
}

class _AddsOver extends StatelessWidget {
  const _AddsOver({required this.group});
  final GroupOrder group;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      leading: AppBackButton(fallback: '${AppRoutes.group}/${group.id}'),
      title: Text(group.name),
    ),
    body: AppStateMessage(
      icon: Icons.lock_clock_outlined,
      title: 'Les ajouts sont terminés',
      message: 'Les plats de ce groupe ne changent plus pour le moment.',
      actionLabel: 'Voir le groupe',
      onAction: () => context.go('${AppRoutes.group}/${group.id}'),
    ),
  );
}
