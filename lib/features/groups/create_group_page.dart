import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/core/state/group_slots.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import 'group_fields.dart';

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({super.key});
  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final _name = TextEditingController();
  late final TextEditingController _me;

  /// Les plats du panier personnel, sans les gâteaux, qui ont leur propre délai.
  late final List<CartItem> _dishes, _cakes;
  late final GroupSlots _slots;
  late bool _copy = _dishes.isNotEmpty;
  bool _choosing = false, _busy = false;
  int _deadline = 60;

  /// Un envoi sans réponse : rien ne change, la même demande repart.
  bool _unconfirmed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _me = TextEditingController(
      text: firstName(context.read<SessionController>().user?.fullName),
    );
    final catalog = context.read<CatalogController>();
    bool cake(CartItem item) => catalog.byId(item.productId)?.isCake == true;
    final items = context.read<CartController>().items;
    _dishes = items.where((item) => !cake(item)).toList();
    _cakes = items.where(cake).toList();
    _slots = GroupSlots(
      items: _dishes,
      pricing: context.read<PricingRepository>(),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _me.dispose();
    _slots.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final address = context.read<SessionController>().selectedAddress;
    final refusal = !validLength(_name.text, maxGroupName)
        ? groupNameRule
        : !validLength(_me.text, maxMemberName)
        ? memberNameRule
        : address == null
        ? 'Choisis une adresse de livraison.'
        : _copy && SlotPicker.missing(_slots, _choosing)
        ? 'Choisis un créneau de livraison.'
        : null;
    if (refusal != null) return setState(() => _error = refusal);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final group = await context.read<GroupsRepository>().create(
        name: _name.text.trim(),
        memberName: _me.text.trim(),
        addressId: address!.id,
        expiresInMinutes: _deadline,
        requestedTime: _copy ? _slots.slot?.startsAt : null,
        items: _copy ? _dishes : const [],
      );
      if (!mounted) return;
      context.read<GroupListController?>()?.load();
      context.pushReplacement('${AppRoutes.group}/${group.id}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _unconfirmed = unconfirmed(error);
        _error = _unconfirmed
            ? unconfirmedGroupMessage
            : userErrorMessage(error);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final address = context.watch<SessionController>().selectedAddress;
    final t = Theme.of(context).textTheme;
    final frozen = _busy || _unconfirmed;
    if (address != null && _slots.addressId != address.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _slots.setAddress(address);
      });
    }
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.cart),
          title: const Text('Commander à plusieurs'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            Text(
              'Chacun choisit ses plats, une seule personne paie et reçoit : toi.',
              style: t.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: _name,
              enabled: !frozen,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom du groupe',
                hintText: 'Midi bureau',
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            MemberNameField(controller: _me, enabled: !frozen),
            const SizedBox(height: AppSpacing.m),
            IgnorePointer(
              ignoring: frozen,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppCard(
                    onTap: () => context.push('${AppRoutes.addresses}?choix=1'),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          color: AppColors.action,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                address?.label ?? 'Aucune adresse sélectionnée',
                                style: t.titleSmall,
                              ),
                              Text(
                                address == null
                                    ? 'Choisis où livrer le groupe.'
                                    : '${address.line1}, ${address.district}. Le groupe ne verra que « ${address.district} ».',
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: AppColors.action,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  DeadlineField(
                    label: 'Ajouts possibles pendant',
                    value: _deadline,
                    onChanged: (value) => setState(() => _deadline = value!),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  if (_dishes.isNotEmpty)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _copy,
                      onChanged: (value) => setState(() => _copy = value!),
                      title: const Text('Copier les plats de mon panier'),
                      subtitle: const Text(
                        'Ton panier personnel reste tel quel.',
                      ),
                    ),
                  if (_cakes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.m),
                      child: AppNotice(
                        message:
                            '${_cakes.map((item) => item.productName).join(', ')} ${_cakes.length > 1 ? 'ne seront pas copiés' : 'ne sera pas copié'} : les gâteaux se commandent à part.',
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text('Livraison', style: t.titleMedium),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  if (_copy) ...[
                    ListenableBuilder(
                      listenable: _slots,
                      builder: (context, _) => SlotPicker(
                        cart: _slots,
                        choosing: _choosing,
                        onChoosing: (value) =>
                            setState(() => _choosing = value),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Text(slotProposalNotice, style: t.bodySmall),
                  ] else
                    const AppNotice(
                      message: 'Dès que possible. Tu pourras proposer une heure dans « Modifier », une fois les premiers plats ajoutés.',
                    ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.m),
              Semantics(
                liveRegion: true,
                child: AppNotice(
                  message: _error!,
                  tone: AppNoticeTone.danger,
                  icon: Icons.error_outline,
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: StickyActionBar(
          child: ElevatedButton(
            onPressed: _busy ? null : _create,
            child: Text(
              _busy
                  ? 'Création…'
                  : _unconfirmed
                  ? 'Vérifier l’envoi'
                  : 'Créer le groupe',
            ),
          ),
        ),
      ),
    );
  }
}
