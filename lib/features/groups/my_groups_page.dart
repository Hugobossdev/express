import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/theme.dart';

import 'group_entry.dart';

class MyGroupsPage extends StatefulWidget {
  const MyGroupsPage({super.key});
  @override
  State<MyGroupsPage> createState() => _MyGroupsPageState();
}

class _MyGroupsPageState extends State<MyGroupsPage> {
  @override
  void initState() {
    super.initState();
    context.read<GroupListController>().load();
  }

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<GroupListController>();
    final items = groups.items;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Mes groupes'),
      ),
      body: items == null
          ? groups.error == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.m),
                    child: CatalogSkeleton(itemCount: 3),
                  )
                : AppStateMessage(
                    icon: Icons.wifi_off,
                    title: 'Groupes indisponibles',
                    message: groups.error!,
                    actionLabel: 'Réessayer',
                    onAction: groups.load,
                  )
          : items.isEmpty
          ? AppStateMessage(
              icon: Icons.groups_outlined,
              title: 'Aucun groupe',
              message: 'Commande à plusieurs : chacun choisit ses plats, une seule personne paie et reçoit.',
              actionLabel: groups.enabled ? 'Créer un groupe' : null,
              onAction: () => context.push(AppRoutes.groupNew),
            )
          : RefreshIndicator(
              onRefresh: groups.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.m),
                children: [
                  if (groups.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.m),
                      child: AppNotice(
                        tone: AppNoticeTone.warning,
                        message: 'Liste non actualisée. ${groups.error!}',
                      ),
                    ),
                  ..._section(context, 'En cours', groups.ongoing),
                  ..._section(context, 'Terminés', [
                    for (final group in items)
                      if (!group.status.ongoing) group,
                  ]),
                  if (groups.hasMore)
                    TextButton(
                      onPressed: groups.more,
                      child: const Text('Voir plus'),
                    ),
                ],
              ),
            ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    String title,
    List<GroupSummary> items,
  ) => [
    if (items.isNotEmpty) ...[
      Semantics(
        header: true,
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      const SizedBox(height: AppSpacing.s),
      for (final group in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.s),
          child: GroupTile(group: group),
        ),
      const SizedBox(height: AppSpacing.m),
    ],
  ];
}
