import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/catalog/kitchen_menu_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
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
    return KitchenMenuPage(
      header: '${group.name} · ${group.kitchenName}',
      fallback: '${AppRoutes.group}/${group.id}',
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
