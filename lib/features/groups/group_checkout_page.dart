import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/group_checkout.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/features/checkout/order_creation_notice.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

import 'group_page.dart';
import 'group_scope.dart';

/// Verrouiller, relire, puis payer une seule fois pour tout le monde.
class GroupCheckoutPage extends StatefulWidget {
  const GroupCheckoutPage({super.key});
  @override
  State<GroupCheckoutPage> createState() => _GroupCheckoutPageState();
}

class _GroupCheckoutPageState extends State<GroupCheckoutPage> {
  /// Créé une fois : l'écran de paiement, ouvert par-dessus, s'en sert encore
  /// quand le groupe change d'état.
  GroupCheckout? _checkout;
  bool _choosingSlot = false;

  @override
  void dispose() {
    _checkout?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<GroupController>();
    final group = controller.group;
    if (group == null) return const GroupPlaceholder();
    final back = AppBackButton(fallback: '${AppRoutes.group}/${group.id}');
    if (!group.isOwner) {
      return Scaffold(
        appBar: AppBar(leading: back),
        body: const AppStateMessage(
          icon: Icons.lock_outline,
          title: 'Réservé à l’organisateur',
          message: 'L’organisateur commande et paie pour le groupe.',
        ),
      );
    }
    if (context.watch<OrderController>().creationAttempt != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: back,
          title: const Text('Reprendre ma commande'),
        ),
        body: const SingleChildScrollView(child: OrderCreationNotice()),
      );
    }
    if (_checkout == null && !group.status.payable) return const GroupPage();
    final checkout = _checkout ??= GroupCheckout(
      controller,
      context.read<PricingRepository>(),
    );
    return ChangeNotifierProvider<CartController>.value(
      value: checkout,
      child: Builder(builder: (context) => _page(context, group, back)),
    );
  }

  void _pay(CartController cart, String groupId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider<CartController>.value(
        value: cart,
        child: ServerPaymentPage(groupId: groupId),
      ),
    ),
  );

  Widget _page(BuildContext context, GroupOrder group, Widget back) {
    final cart = context.watch<CartController>();
    final address = context
        .watch<SessionController>()
        .addresses
        .where((address) => address.id == group.addressId)
        .firstOrNull;
    final slotMissing = SlotPicker.missing(cart, _choosingSlot);
    final canPay = cart.readyToPay && !slotMissing;
    final refused = cart.quoteError != null && !slotMissing;
    final blocked = [
      if (refused)
        for (final member in group.members)
          for (final line in member.lines)
            if (line.blocked case final reason?)
              '${member.name}, ${line.productName} : $reason',
    ];
    final totals = group.totals;
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: back,
          title: const Text('Commander pour le groupe'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            // Hauteur réservée : la page ne saute pas à chaque devis.
            SizedBox(
              height: 4,
              child: cart.quoteLoading
                  ? const LinearProgressIndicator(
                      semanticsLabel: 'Calcul du devis',
                    )
                  : null,
            ),
            if (refused)
              _gap(
                Semantics(
                  liveRegion: true,
                  child: AppNotice(
                    tone: AppNoticeTone.danger,
                    icon: Icons.error_outline,
                    message: [cart.quoteError!, ...blocked].join('\n'),
                  ),
                ),
              ),
            if (cart.couponError != null)
              _gap(
                AppNotice(
                  tone: AppNoticeTone.warning,
                  icon: Icons.local_offer_outlined,
                  message: '${cart.couponError!} Le code a été retiré.',
                ),
              ),
            if (!cart.quoteLoading &&
                !cart.readyToPay &&
                !slotMissing &&
                blocked.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: cart.refreshQuote,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Recalculer le devis'),
                ),
              ),
            const SectionHeader(title: 'Livraison'),
            _gap(
              AppCard(
                child: Text(
                  address == null
                      ? 'Adresse du groupe${group.area == null ? '' : ', ${group.area}'}'
                      : '${address.label}, ${address.line1}, ${address.district}',
                ),
              ),
            ),
            _gap(
              SlotPicker(
                cart: cart,
                choosing: _choosingSlot,
                onChoosing: (value) => setState(() => _choosingSlot = value),
              ),
            ),
            const SectionHeader(title: 'Plats du groupe'),
            for (final member in group.members)
              if (member.lines.isNotEmpty)
                _gap(GroupMemberCard(group: group, member: member)),
            _gap(const CouponField()),
            _gap(const CartInstructionsField()),
            if (totals != null)
              GroupTotalsCard(
                totals: totals,
                label: cart.readyToPay ? 'Total confirmé' : 'Total indicatif',
              ),
          ],
        ),
        bottomNavigationBar: StickyActionBar(
          child: blocked.isNotEmpty
              ? ElevatedButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('${AppRoutes.group}/${group.id}'),
                  child: const Text('Revoir les plats'),
                )
              : ElevatedButton(
                  onPressed: canPay ? () => _pay(cart, group.id) : null,
                  child: Text(
                    cart.quoteLoading
                        ? 'Calcul du devis…'
                        : slotMissing
                        ? 'Choisis un créneau'
                        : canPay && cart.quote.total == 0
                        ? 'Continuer'
                        : 'Choisir le paiement',
                  ),
                ),
        ),
      ),
    );
  }
}

Widget _gap(Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: AppSpacing.m),
  child: child,
);
