import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/core/state/group_slots.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import 'group_fields.dart';
import 'group_scope.dart';

/// Nom, heure limite, adresse et horaire proposé, tant que rien n'est verrouillé.
class EditGroupPage extends StatelessWidget {
  const EditGroupPage({super.key});
  @override
  Widget build(BuildContext context) {
    final group = context.watch<GroupController>().group;
    return group == null
        ? const GroupPlaceholder()
        : group.isOwner
        ? _EditForm(group: group)
        : Scaffold(
            appBar: AppBar(
              leading: AppBackButton(
                fallback: '${AppRoutes.group}/${group.id}',
              ),
            ),
            body: const AppStateMessage(
              icon: Icons.lock_outline,
              title: 'Réservé à l’organisateur',
              message: 'Seul l’organisateur modifie le groupe.',
            ),
          );
  }
}

class _EditForm extends StatefulWidget {
  const _EditForm({required this.group});
  final GroupOrder group;
  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  /// Le groupe à l'ouverture : seul ce que la personne change est envoyé.
  late final GroupOrder _start;
  late final TextEditingController _name;
  late final GroupSlots _slots;
  Address? _address;
  int? _deadline;
  bool _newTime = false, _choosing = false, _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start = widget.group;
    _name = TextEditingController(text: _start.name);
    _address = context
        .read<SessionController>()
        .addresses
        .where((address) => address.id == _start.addressId)
        .firstOrNull;
    _slots = GroupSlots(
      items: [
        for (final member in _start.members)
          for (final line in member.lines) ?line.item,
      ],
      pricing: context.read<PricingRepository>(),
    );
    if (_address != null) _slots.setAddress(_address!);
  }

  @override
  void dispose() {
    _name.dispose();
    _slots.dispose();
    super.dispose();
  }

  Future<void> _pickAddress() async {
    final session = context.read<SessionController>();
    await context.push('${AppRoutes.addresses}?choix=1');
    final chosen = session.selectedAddress;
    if (!mounted || chosen == null) return;
    setState(() => _address = chosen);
    _slots.setAddress(chosen);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final refusal = !validLength(name, maxGroupName)
        ? groupNameRule
        : _newTime && SlotPicker.missing(_slots, _choosing)
        ? 'Choisis un créneau de livraison.'
        : null;
    setState(() {
      _error = refusal;
      _busy = refusal == null;
    });
    if (refusal != null) return;
    final controller = context.read<GroupController>();
    final failed = await sendToGroup(
      context,
      () => controller.edit(
        name: name == _start.name ? null : name,
        expiresInMinutes: _deadline,
        slot: _newTime ? GroupSlot(_slots.slot?.startsAt) : null,
        addressId: _address?.id == _start.addressId ? null : _address?.id,
      ),
      done: 'Groupe modifié',
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (failed != null) return;
    context.canPop()
        ? context.pop()
        : context.go('${AppRoutes.group}/${_start.id}');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: AppBackButton(fallback: '${AppRoutes.group}/${_start.id}'),
        title: const Text('Modifier le groupe'),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nom du groupe'),
            ),
            const SizedBox(height: AppSpacing.m),
            DeadlineField(
              label: 'Ajouts possibles pendant',
              keep: 'Ne pas changer',
              value: _deadline,
              onChanged: (value) => setState(() => _deadline = value),
            ),
            const SizedBox(height: AppSpacing.m),
            GroupAddressCard(address: _address, onTap: _pickAddress),
            const SizedBox(height: AppSpacing.m),
            Semantics(
              header: true,
              child: Text('Livraison', style: t.titleMedium),
            ),
            const SizedBox(height: AppSpacing.s),
            if (_newTime) ...[
              ListenableBuilder(
                listenable: _slots,
                builder: (context, _) => SlotPicker(
                  cart: _slots,
                  choosing: _choosing,
                  onChoosing: (value) => setState(() => _choosing = value),
                ),
              ),
              const SizedBox(height: AppSpacing.s),
              Text(slotProposalNotice, style: t.bodySmall),
            ] else ...[
              Text(_start.slotLabel ?? 'Dès que possible'),
              if (_start.members.any((m) => m.lines.isNotEmpty))
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _newTime = true),
                    child: const Text('Changer l’horaire'),
                  ),
                )
              else
                const AppNotice(
                  message: 'Tu pourras proposer une heure une fois les premiers plats ajoutés.',
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.m),
              Semantics(
                liveRegion: true,
                child: AppNotice(message: _error!, tone: AppNoticeTone.danger),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Enregistrement…' : 'Enregistrer'),
        ),
      ),
    );
  }
}
