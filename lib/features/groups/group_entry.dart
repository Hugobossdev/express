import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

/// Dans le panier : les groupes en cours, et de quoi en créer ou en rejoindre un.
/// Rien quand l'option est fermée et qu'aucun groupe n'attend.
class GroupEntry extends StatelessWidget {
  const GroupEntry({super.key});

  static bool _nothing(GroupListController groups) =>
      !groups.enabled && !groups.unread && groups.ongoing.isEmpty;

  /// Au-dessus du panier vide, qui reste centré quand il n'y a rien à montrer.
  static Widget above(Widget message) => Builder(
    builder: (context) {
      final groups = context.watch<GroupListController?>();
      if (groups == null || _nothing(groups)) {
        return message;
      }
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [const GroupEntry(), message],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupListController?>();
    if (groups == null || _nothing(groups)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in groups.ongoing)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.s),
              child: GroupTile(group: group),
            ),
          if (groups.unread) ...[
            AppNotice(
              tone: AppNoticeTone.warning,
              title: 'Groupes indisponibles',
              message: groups.error!,
            ),
            TextButton(onPressed: groups.load, child: const Text('Réessayer')),
          ],
          if (groups.enabled)
            Wrap(
              spacing: AppSpacing.s,
              children: [
                TextButton.icon(
                  onPressed: () => context.push(AppRoutes.groupNew),
                  icon: const Icon(Icons.groups_outlined),
                  label: const Text('Commander à plusieurs'),
                ),
                TextButton.icon(
                  onPressed: () => context.push(AppRoutes.groupJoin),
                  icon: const Icon(Icons.pin_outlined),
                  label: const Text('J’ai un code'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Un groupe en une ligne : son nom, son état, ce qui presse.
class GroupTile extends StatelessWidget {
  const GroupTile({super.key, required this.group});
  final GroupSummary group;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final people =
        '${group.memberCount} participant${group.memberCount > 1 ? 's' : ''}';
    return MergeSemantics(
      child: AppCard(
        onTap: () => context.push('${AppRoutes.group}/${group.id}'),
        child: Row(
          children: [
            const Icon(Icons.groups_outlined, color: AppColors.action),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(group.name, style: t.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    [
                      group.status == GroupStatus.open &&
                              group.deadlineLabel != null
                          ? 'Ajouts jusqu’à ${group.deadlineLabel}'
                          : group.status.label,
                      if (!group.isOwner && group.ownerName != null)
                        'avec ${group.ownerName}',
                      people,
                    ].join(' · '),
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.action),
          ],
        ),
      ),
    );
  }
}
