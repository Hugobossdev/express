import 'order_creation_notice.dart';
import '../../core/state/order_controller.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';

import '../cart/cart_sync_panel.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/choice_tile.dart';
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
  Future<void> chooseTime() async {
    final now = DateTime.now();
    final selected = context.read<CartController>().requestedTime?.toLocal();
    final first = DateUtils.dateOnly(now);
    final last = DateUtils.dateOnly(now.add(const Duration(days: 180)));
    final desired = DateUtils.dateOnly(
      selected ?? now.add(const Duration(days: 1)),
    );
    final initial = desired.isBefore(first)
        ? first
        : desired.isAfter(last)
        ? last
        : desired;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      builder: (_, child) => AccessibleActions(child: child!),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: selected == null
          ? const TimeOfDay(hour: 12, minute: 0)
          : TimeOfDay.fromDateTime(selected),
      builder: (_, child) => AccessibleActions(child: child!),
    );
    if (!mounted || time == null) return;
    final slot = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!slot.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cette heure est déjà passée. Choisis-en une autre.'),
        ),
      );
      return;
    }
    await context.read<CartController>().setRequestedTime(slot);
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
    final canPay = cart.readyToPay && address != null && zoneServed;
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

    final scheduled = cart.requestedTime != null;
    // What still blocks the payment, said next to the action. The quote
    // being computed is short-lived: the button says it, nothing moves.
    final blocked = canPay || cart.quoteLoading
        ? null
        : address == null
        ? 'Sélectionne une adresse de livraison.'
        : !zoneServed
        ? 'Zone non desservie : choisis une autre adresse.'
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
                    ChoiceTile(
                      title: 'Au plus tôt',
                      subtitle: 'Selon la disponibilité de la cuisine',
                      selected: !scheduled,
                      enabled: !cart.busy,
                      onTap: () {
                        if (scheduled) cart.setRequestedTime(null);
                      },
                    ),
                    const SizedBox(height: 8),
                    ChoiceTile(
                      title: 'À une date souhaitée',
                      subtitle: scheduled
                          ? Formatters.dateTime(cart.requestedTime!.toLocal())
                          : 'Choisis le jour et l’heure',
                      selected: scheduled,
                      enabled: !cart.busy,
                      onTap: chooseTime,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: chooseTime,
                          icon: const Icon(Icons.calendar_month),
                          label: const Text('Modifier la date et l’heure'),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s),
                    Text(
                      'Heures affichées selon l’heure de ton téléphone. La cuisine confirme le créneau au calcul du devis.',
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                        height: 1.4,
                      ),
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
              if (cart.quoteError != null) ...[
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
              if (!cart.quoteLoading && !cart.readyToPay)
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
                          for (final i in cart.items)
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
