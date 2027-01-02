import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/features/builder/widgets/composition_name_dialog.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:miadounou/theme.dart';

import 'group_fields.dart';
import 'group_scope.dart';
import 'share_group.dart';

/// Le panier commun : qui participe, ce que chacun a choisi, et le total.
class GroupPage extends StatelessWidget {
  const GroupPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<GroupController>();
    final group = controller.group;
    if (group == null) return const GroupPlaceholder();
    final editable =
        group.status == GroupStatus.open ||
        group.status == GroupStatus.addsClosed;
    final totals = group.totals;
    final portions = group.portions ?? 0, room = group.slotPortions;
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.cart),
          title: Text(group.name),
          actions: [
            if (editable || group.isOwner && group.status == GroupStatus.locked)
              _GroupMenu(group: group, editable: editable),
          ],
        ),
        bottomNavigationBar: _ownerAction(context, group),
        body: RefreshIndicator(
          onRefresh: controller.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              if (controller.busy) const LinearProgressIndicator(),
              if (controller.error != null)
                _gap(
                  AppNotice(
                    tone: AppNoticeTone.warning,
                    icon: Icons.wifi_off,
                    message: 'Dernier état connu. ${controller.error!}',
                  ),
                ),
              _gap(_GroupHeader(group: group)),
              if (group.isOwner && group.status == GroupStatus.open)
                _gap(_InvitationCard(group: group)),
              for (final member in [
                group.me,
                ...group.members.where((member) => !member.isMe),
              ])
                _gap(
                  GroupMemberCard(
                    group: group,
                    member: member,
                    editable: editable,
                  ),
                ),
              if (editable && room != null && portions > room)
                _gap(
                  AppNotice(
                    tone: AppNoticeTone.warning,
                    message:
                        'La cuisine prépare $room plats par créneau et le groupe en compte $portions. Il faudra en retirer avant de commander.',
                  ),
                ),
              if (totals != null)
                GroupTotalsCard(
                  totals: totals,
                  label: editable ? 'Total indicatif' : 'Total',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La suite pour l'organisateur, selon l'état du groupe.
Widget? _ownerAction(BuildContext context, GroupOrder group) {
  if (!group.isOwner) return null;
  void checkout() => context.push('${AppRoutes.group}/${group.id}/commander');
  final orderId = group.orderId;
  final (String, VoidCallback)? action = switch (group.status) {
    GroupStatus.open || GroupStatus.addsClosed
        when group.members.any((member) => member.lines.isNotEmpty) =>
      (
        'Verrouiller et commander',
        () async {
          if (await _readyToLock(context, group)) checkout();
        },
      ),
    GroupStatus.locked => ('Continuer la commande', checkout),
    GroupStatus.awaitingPayment when orderId != null => (
      'Payer la commande',
      () => context.push('${AppRoutes.payment}?commande=$orderId'),
    ),
    GroupStatus.ordered when orderId != null => (
      'Suivre la commande',
      () => context.push('${AppRoutes.tracking}/$orderId'),
    ),
    GroupStatus.canceled when group.canResume => (
      'Reprendre le groupe',
      () async {
        final controller = context.read<GroupController>();
        if (await sendToGroup(context, controller.reopen) == null) checkout();
      },
    ),
    _ => null,
  };
  if (action == null) return null;
  return StickyActionBar(
    child: ElevatedButton(
      onPressed: context.watch<GroupController>().busy ? null : action.$2,
      child: Text(action.$1, textAlign: TextAlign.center),
    ),
  );
}

/// Les plats de ceux qui n'ont pas terminé sont gardés : l'organisateur le sait avant.
Future<bool> _readyToLock(BuildContext context, GroupOrder group) async {
  final others = group.members.where((member) => !member.isMe);
  final warnings = [
    for (final member in others)
      if (member.lines.isEmpty)
        '${member.name} n’a aucun plat.'
      else if (!member.done)
        '${member.name} n’a pas terminé : ses plats actuels sont gardés.',
  ];
  return warnings.isEmpty ||
      await confirmDialog(
            context,
            title: 'Verrouiller maintenant ?',
            message: [
              ...warnings,
              'Ensuite, plus personne ne peut ajouter ni modifier un plat.',
            ].join('\n'),
            confirmLabel: 'Verrouiller',
            cancelLabel: 'Attendre',
          ) &&
          context.mounted;
}

Future<void> _reopen(BuildContext context) async {
  final controller = context.read<GroupController>();
  final yes = await confirmDialog(
    context,
    title: 'Rouvrir les ajouts ?',
    message: 'Chacun pourra de nouveau modifier ses plats. Le devis en cours sera abandonné.',
    confirmLabel: 'Rouvrir',
  );
  if (!yes || !context.mounted) return;
  var refusal = await sendToGroup(context, controller.reopen);
  int? minutes = 30;
  var asap = false;
  // Le serveur dit ce qui ne va plus : l'heure limite, puis peut-être la plage.
  while (refusal is ApiException) {
    if (_slotGone.contains(refusal.code)) {
      asap = true;
    } else if (refusal.code != 'GROUP_DEADLINE_REQUIRED') {
      return;
    }
    if (!context.mounted) return;
    minutes = await showDialog<int>(
      context: context,
      builder: (_) => _NewDeadline(minutes: minutes!, asap: asap),
    );
    if (minutes == null || !context.mounted) return;
    refusal = await sendToGroup(
      context,
      () => controller.reopen(
        expiresInMinutes: minutes,
        slot: asap ? const GroupSlot(null) : null,
      ),
    );
  }
}

const _slotGone = {'GROUP_DEADLINE_AFTER_SLOT', 'SLOT_TOO_SOON'};

class _NewDeadline extends StatefulWidget {
  const _NewDeadline({required this.minutes, required this.asap});
  final int minutes;

  /// La plage du groupe est trop proche ou passée.
  final bool asap;
  @override
  State<_NewDeadline> createState() => _NewDeadlineState();
}

class _NewDeadlineState extends State<_NewDeadline> {
  late int? _minutes = widget.minutes;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Nouvelle heure limite'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.asap) ...[
          const Text(
            'L’heure de livraison prévue est trop proche ou passée. Le groupe passera en livraison dès que possible ; tu pourras choisir une autre heure dans « Modifier le groupe ».',
          ),
          const SizedBox(height: AppSpacing.m),
        ],
        DeadlineField(
          label: 'Fin des ajouts dans',
          value: _minutes,
          onChanged: (value) => _minutes = value,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _minutes),
        child: const Text('Rouvrir'),
      ),
    ],
  );
}

/// Ce que le groupe coûte, selon le serveur.
class GroupTotalsCard extends StatelessWidget {
  const GroupTotalsCard({super.key, required this.totals, required this.label});
  final GroupTotals totals;
  final String label;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      children: [
        SummaryRow(label: 'Articles', value: Formatters.price(totals.subtotal)),
        SummaryRow(
          label: 'Livraison',
          value: Formatters.price(totals.deliveryFee),
        ),
        if (totals.serviceFee > 0)
          SummaryRow(
            label: 'Emballage',
            value: Formatters.price(totals.serviceFee),
          ),
        if (totals.discount > 0)
          SummaryRow(
            label: 'Remise',
            value: '- ${Formatters.price(totals.discount)}',
            valueColor: AppColors.success,
          ),
        const Divider(height: 22),
        SummaryRow(
          label: label,
          value: Formatters.price(totals.total),
          emphasize: true,
        ),
      ],
    ),
  );
}

Widget _gap(Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: AppSpacing.m),
  child: child,
);

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});
  final GroupOrder group;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final owner = group.isOwner;
    final state = switch (group.status) {
      GroupStatus.open =>
        'Ajouts jusqu’à ${group.deadlineLabel ?? 'l’heure limite'}',
      GroupStatus.addsClosed =>
        owner
            ? 'L’heure limite est passée. Commande, ou repousse l’heure dans « Modifier le groupe ».'
            : 'L’heure limite est passée. L’organisateur va commander.',
      GroupStatus.locked =>
        owner
            ? 'Les plats sont figés. Il te reste à payer.'
            : 'Les plats sont figés. L’organisateur termine la commande.',
      GroupStatus.awaitingPayment =>
        owner
            ? 'La commande attend ton paiement.'
            : 'La commande attend le paiement de l’organisateur.',
      GroupStatus.ordered => [
        'C’est commandé.',
        if (group.orderStep case final step?) '${expressStatusLabel(step)}.',
      ].join(' '),
      GroupStatus.expired => 'Ce groupe a expiré. Rien n’a été commandé.',
      GroupStatus.canceled =>
        group.canResume
            ? 'La commande n’a pas abouti. Tu peux la reprendre avec les mêmes plats.'
            : 'Ce groupe est annulé.',
      GroupStatus.unknown =>
        'Mets l’application à jour pour voir l’état de ce groupe.',
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(group.status.label, style: t.titleMedium),
          const SizedBox(height: 2),
          Text(state, style: t.bodyMedium),
          const SizedBox(height: AppSpacing.s),
          Text(
            [
              if (!owner && group.ownerName != null)
                'Organisé par ${group.ownerName}',
              group.kitchenName,
              if (group.area != null) 'Livraison à ${group.area}',
              group.slotLabel ?? 'Dès que possible',
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
          ),
        ],
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({required this.group});
  final GroupOrder group;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Code d’invitation', style: t.bodySmall),
          Text(
            spokenCode(group.code!),
            // Lu lettre à lettre.
            semanticsLabel: group.code!.split('').join(' '),
            style: t.titleLarge?.copyWith(letterSpacing: 2),
          ),
          Wrap(
            spacing: AppSpacing.s,
            children: [
              TextButton.icon(
                onPressed: () => copyInvitation(context, group),
                icon: const Icon(Icons.copy),
                label: const Text('Copier l’invitation'),
              ),
              TextButton.icon(
                onPressed: () => sendOnWhatsApp(context, group),
                icon: const Icon(Icons.send_outlined),
                label: const Text('WhatsApp'),
              ),
              TextButton(
                onPressed: () => _confirmed(
                  context,
                  title: 'Remplacer le code ?',
                  message: 'L’ancien code ne marchera plus. Les personnes déjà dans le groupe y restent.',
                  label: 'Remplacer',
                  send: (group) => group.replaceCode(),
                ),
                child: const Text('Remplacer le code'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Confirme, envoie, explique un refus. Vrai si c'est fait.
Future<bool> _confirmed(
  BuildContext context, {
  required String title,
  required String message,
  required String label,
  required Future<void> Function(GroupController group) send,
  String cancelLabel = 'Annuler',
}) async {
  final group = context.read<GroupController>();
  final yes = await confirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: label,
    cancelLabel: cancelLabel,
    destructive: true,
  );
  if (!yes || !context.mounted) return false;
  return await sendToGroup(context, () => send(group)) == null;
}

String _dishes(GroupMember member) => member.lines
    .map((line) => '${line.quantity} × ${line.productName}')
    .join(', ');

class _GroupMenu extends StatelessWidget {
  const _GroupMenu({required this.group, required this.editable});
  final GroupOrder group;
  final bool editable;

  Future<void> _rename(BuildContext context) async {
    final controller = context.read<GroupController>();
    await sendToGroup(
      context,
      () => askName(
        context,
        title: 'Ton prénom dans ce groupe',
        name: group.me.name,
        label: 'Prénom',
        max: maxMemberName,
        rule: memberNameRule,
        send: (name) async {
          await controller.rename(name);
          return true;
        },
      ),
    );
  }

  Future<void> _leave(BuildContext context) async {
    final dishes = _dishes(group.me);
    final router = GoRouter.of(context);
    final left = await _confirmed(
      context,
      title: 'Quitter le groupe ?',
      message: dishes.isEmpty
          ? 'Tu pourras revenir avec le code.'
          : 'Tes plats seront supprimés : $dishes. Tu pourras revenir avec le code.',
      label: 'Quitter',
      send: (group) => group.leave(),
    );
    if (left) router.go(AppRoutes.groups);
  }

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: 'Options du groupe',
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      if (group.status == GroupStatus.open)
        PopupMenuItem(
          value: () => _rename(context),
          child: const Text('Changer mon prénom'),
        ),
      if (group.isOwner && editable)
        PopupMenuItem(
          value: () => context.push('${AppRoutes.group}/${group.id}/modifier'),
          child: const Text('Modifier le groupe'),
        ),
      if (group.status == GroupStatus.locked)
        PopupMenuItem(
          value: () => _reopen(context),
          child: const Text('Rouvrir les ajouts'),
        ),
      group.isOwner
          ? PopupMenuItem(
              value: () => _confirmed(
                context,
                title: 'Annuler ce groupe ?',
                message: 'Les plats de tout le monde seront abandonnés. Rien ne sera commandé.',
                label: 'Oui, annuler',
                cancelLabel: 'Garder le groupe',
                send: (group) => group.cancel(),
              ),
              child: const Text('Annuler le groupe'),
            )
          : PopupMenuItem(
              value: () => _leave(context),
              child: const Text('Quitter le groupe'),
            ),
    ],
  );
}

class GroupMemberCard extends StatelessWidget {
  const GroupMemberCard({
    super.key,
    required this.group,
    required this.member,
    this.editable = false,
  });
  final GroupOrder group;
  final GroupMember member;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final open = editable && group.status == GroupStatus.open;
    final name = member.isMe ? '${member.name} (toi)' : member.name;
    final state = member.lines.isEmpty
        ? 'aucun plat'
        : !editable
        ? null
        : member.done
        ? 'terminé'
        : 'en cours';
    final price = Formatters.price(member.subtotal);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: [name, ?state, price].join(', '),
                  header: true,
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: t.titleSmall),
                      Text(
                        [?state, price].join(' · '),
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (group.isOwner && editable && !member.isOwner)
                IconButton(
                  tooltip: 'Retirer ${member.name}',
                  icon: const Icon(Icons.person_remove_outlined),
                  onPressed: () => _confirmed(
                    context,
                    title: 'Retirer ${member.name} ?',
                    message: [
                      if (member.lines.isNotEmpty)
                        'Ses plats seront supprimés : ${_dishes(member)}.',
                      'Cette personne ne pourra pas revenir dans ce groupe.',
                    ].join(' '),
                    label: 'Retirer',
                    send: (group) => group.removeMember(member.id),
                  ),
                ),
            ],
          ),
          for (final line in member.lines) ...[
            const Divider(height: 22),
            _Line(
              line: line,
              canEdit: open && member.isMe,
              canDelete:
                  open && member.isMe ||
                  group.isOwner && editable && line.blocked != null,
              groupId: group.id,
              author: member.isMe ? null : member.name,
            ),
          ],
          if (member.isMe && open) ...[
            const SizedBox(height: AppSpacing.m),
            ElevatedButton.icon(
              onPressed: () =>
                  context.push('${AppRoutes.group}/${group.id}/plats'),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un plat'),
            ),
            if (member.lines.isNotEmpty || member.done) ...[
              const SizedBox(height: AppSpacing.s),
              OutlinedButton(
                onPressed: () {
                  final controller = context.read<GroupController>();
                  sendToGroup(context, () => controller.setDone(!member.done));
                },
                child: Text(
                  member.done ? 'Je n’ai pas terminé' : 'J’ai terminé',
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.line,
    required this.canEdit,
    required this.canDelete,
    required this.groupId,
    required this.author,
  });
  final GroupLine line;
  final bool canEdit, canDelete;
  final String groupId;
  final String? author;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final soft = t.bodySmall?.copyWith(color: AppColors.secondaryText);
    final removals = [
      for (final removal in line.item?.removals ?? const [])
        'Sans ${removal.label}',
    ].join(' • ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${line.quantity} × ${line.productName}',
                      style: t.bodyMedium,
                    ),
                    if (line.details.isNotEmpty)
                      Text(line.details, style: soft),
                    if (removals.isNotEmpty) Text(removals, style: soft),
                    if (line.item?.note case final note?)
                      Text('Note : $note', style: soft),
                    Text(
                      line.previousUnitPrice == null
                          ? Formatters.price(line.lineTotal)
                          : '${Formatters.price(line.lineTotal)} (prix changé : l’unité passe de ${Formatters.price(line.previousUnitPrice!)} à ${Formatters.price(line.unitPrice)})',
                      style: t.labelLarge,
                    ),
                  ],
                ),
              ),
            ),
            if (canEdit && line.item != null)
              IconButton(
                tooltip: 'Modifier ${line.productName}',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push(
                  AppRoutes.groupDish(groupId, line.productId, lineId: line.id),
                ),
              ),
            if (canDelete)
              IconButton(
                tooltip: 'Supprimer ${line.productName}',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confirmed(
                  context,
                  title: 'Supprimer ce plat ?',
                  message: author == null
                      ? '${line.quantity} × ${line.productName} sera retiré du groupe.'
                      : 'Le plat de $author, ${line.quantity} × ${line.productName}, sera retiré du groupe.',
                  label: 'Supprimer',
                  send: (group) => group.remove(line),
                ),
              ),
          ],
        ),
        if (line.blocked != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.s),
            child: AppNotice(
              tone: AppNoticeTone.warning,
              message: line.blocked!,
            ),
          ),
      ],
    );
  }
}
