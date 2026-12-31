import 'order_creation_notice.dart';
import '../../core/state/order_controller.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';

import '../cart/cart_sync_panel.dart';
import 'slot_picker.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/motion.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-22 — Checkout : adresse, créneau, récapitulatif, paiement.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  bool _choosingSlot = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Hours read earlier may be past, or the kitchen open since.
    final cart = context.read<CartController>()..forgetAvailability();
    _lifecycle = AppLifecycleListener(
      onResume: () => cart.loadAvailability(wanted: cart.wanted),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    if (context.watch<OrderController?>()?.creationAttempt != null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Reprendre ma commande')),
        body: const SingleChildScrollView(child: OrderCreationNotice()),
      );
    }
    final address = session.selectedAddress;
    final zoneServed = session.zone.served;
    if (address != null && cart.addressId != address.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.read<CartController>().setAddress(address);
      });
    }
    final slotMissing = SlotPicker.missing(cart, _choosingSlot);
    final canPay =
        cart.readyToPay && address != null && zoneServed && !slotMissing;
    if (cart.needsChoice || cart.syncError != null || !cart.initialized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Confirmer le panier')),
        body: const SingleChildScrollView(child: CartSyncPanel()),
      );
    }

    if (cart.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Commander')),
        body: AppStateMessage(
          icon: Icons.shopping_bag_outlined,
          title: 'Panier vide',
          message: 'Ajoute des articles avant de passer commande.',
          actionLabel: 'Voir le menu',
          onAction: () => context.go(AppRoutes.home),
        ),
      );
    }

    // What still blocks the payment, said next to the action. The quote
    // being computed is short-lived: the button says it, nothing moves.
    final blocked = canPay || cart.quoteLoading
        ? null
        : address == null
        ? 'Sélectionne une adresse de livraison.'
        : !zoneServed
        ? 'Zone non desservie : choisis une autre adresse.'
        : slotMissing
        ? 'Choisis un créneau de livraison.'
        : 'Devis à confirmer : recalcule-le pour continuer.';

    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Commander')),
        body: EntranceGroup(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              AppSpacing.l,
            ),
            children: [
              EntranceItem(
                index: 0,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionTitle('Adresse de livraison'),
                    AppCard(
                      onTap: () =>
                          context.push('${AppRoutes.addresses}?choix=1'),
                      child: Row(
                        children: [
                          const _IconDisc(Icons.location_on_outlined),
                          const SizedBox(width: 12),
                          Expanded(
                            child: address == null
                                ? Text(
                                    'Aucune adresse sélectionnée',
                                    style: t.bodyMedium?.copyWith(
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(address.label, style: t.titleSmall),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${address.line1}, ${address.district}',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: t.bodySmall?.copyWith(
                                          color: AppColors.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                          const SizedBox(width: AppSpacing.s),
                          Text(
                            address == null ? 'Choisir' : 'Modifier',
                            style: t.labelLarge?.copyWith(
                              color: AppColors.action,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppColors.action,
                          ),
                        ],
                      ),
                    ),
                    if (!zoneServed) ...[
                      const SizedBox(height: AppSpacing.s),
                      const AppNotice(
                        tone: AppNoticeTone.danger,
                        icon: Icons.location_off_outlined,
                        title: 'Zone non desservie',
                        message: 'Choisis une adresse située dans une zone couverte pour continuer.',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.l),
              EntranceItem(
                index: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionTitle('Créneau de livraison'),
                    SlotPicker(
                      cart: cart,
                      choosing: _choosingSlot,
                      onChoosing: (value) =>
                          setState(() => _choosingSlot = value),
                    ),
                  ],
                ),
              ),
              if (cart.quoteLoading) ...[
                const SizedBox(height: AppSpacing.m),
                LinearProgressIndicator(
                  minHeight: 4,
                  backgroundColor: AppColors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  semanticsLabel: 'Calcul du devis',
                ),
              ],
              // Ordering now is refused and the slot section already says why.
              if (cart.quoteError != null && !slotMissing) ...[
                const SizedBox(height: AppSpacing.m),
                AppNotice(
                  message: cart.quoteError!,
                  tone: AppNoticeTone.danger,
                  icon: Icons.error_outline,
                ),
              ],
              if (cart.couponError != null) ...[
                const SizedBox(height: AppSpacing.m),
                AppNotice(
                  message: '${cart.couponError!} Le code a été retiré.',
                  tone: AppNoticeTone.warning,
                  icon: Icons.local_offer_outlined,
                ),
              ],
              if (!cart.quoteLoading && !cart.readyToPay && !slotMissing)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: cart.refreshQuote,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Recalculer le devis'),
                  ),
                ),
              const SizedBox(height: AppSpacing.l),
              EntranceItem(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionTitle(
                      'Récapitulatif',
                      trailing:
                          '${cart.count} article${cart.count > 1 ? 's' : ''}',
                    ),
                    AppCard(
                      child: Column(
                        children: [
                          for (final i in cart.quotedItems)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  FoodImage(
                                    asset: i.imageAsset,
                                    width: 48,
                                    height: 48,
                                    radius: AppRadius.sm,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${i.quantity}× ${i.productName}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: t.titleSmall?.copyWith(
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (i.summaryLine.isNotEmpty)
                                          Text(
                                            i.summaryLine,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: t.bodySmall?.copyWith(
                                              color: AppColors.secondaryText,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.s),
                                  Text(
                                    Formatters.price(i.lineTotal),
                                    style: t.labelLarge?.copyWith(
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Divider(height: 12),
                          SummaryRow(
                            label: 'Sous-total',
                            value: Formatters.price(cart.quote.subtotal),
                          ),
                          // Without a server quote the fees are unknown, not zero.
                          SummaryRow(
                            label: 'Livraison',
                            value: cart.quote.quoteId == null
                                ? 'À confirmer'
                                : cart.quote.deliveryFee == 0
                                ? 'Offerte'
                                : Formatters.price(cart.quote.deliveryFee),
                          ),
                          SummaryRow(
                            label: 'Emballage',
                            value: cart.quote.quoteId == null
                                ? 'À confirmer'
                                : Formatters.price(cart.quote.serviceFee),
                          ),
                          if (cart.quote.discount > 0)
                            SummaryRow(
                              label: 'Remise',
                              value:
                                  '- ${Formatters.price(cart.quote.discount)}',
                              valueColor: AppColors.success,
                            ),
                          const Divider(height: 18),
                          SummaryRow(
                            label: cart.quote.quoteId == null
                                ? 'Total indicatif'
                                : 'Total confirmé',
                            value: Formatters.price(cart.quote.total),
                            emphasize: true,
                          ),
                        ],
                      ),
                    ),
                    if (cart.orderInstructions.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.s + 4),
                      AppCard(
                        color: AppColors.surfaceSoft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.edit_note,
                              color: AppColors.action,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cart.orderInstructions,
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.text,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              const AppNotice(
                message: 'La disponibilité et le total sont confirmés par la cuisine. Le paiement est validé après confirmation du service de paiement.',
                icon: Icons.info_outline,
                tone: AppNoticeTone.warning,
              ),
              const SizedBox(height: AppSpacing.m),
            ],
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (blocked != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: AppSpacing.s),
                      Expanded(
                        child: Text(
                          blocked,
                          style: t.bodySmall?.copyWith(color: AppColors.text),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s + 4),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          // Without a server quote the fees are missing.
                          cart.quote.quoteId == null
                              ? 'Total indicatif'
                              : 'Total confirmé',
                          style: t.labelMedium?.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.price(cart.quote.total),
                            maxLines: 1,
                            style: t.titleLarge?.copyWith(
                              fontSize: 20,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: canPay
                          ? () => context.push(AppRoutes.payment)
                          : null,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          !canPay && cart.quoteLoading
                              ? 'Calcul du devis…'
                              : canPay && cart.quote.total == 0
                              ? 'Continuer'
                              : 'Choisir le paiement',
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Title of a checkout step, with an optional count on the right.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(title, style: t.titleMedium)),
          if (trailing != null)
            Text(
              trailing!,
              style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
        ],
      ),
    );
  }
}

/// Soft round backdrop for the icon that opens a card.
class _IconDisc extends StatelessWidget {
  const _IconDisc(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: const BoxDecoration(
      color: AppColors.surfaceSoft,
      shape: BoxShape.circle,
    ),
    child: Icon(icon, size: 22, color: AppColors.primaryDeep),
  );
}
