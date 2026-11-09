import 'order_creation_notice.dart';
import '../../core/state/order_controller.dart';
import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';

import '../cart/cart_sync_panel.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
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
    await context.read<CartController>().setRequestedTime(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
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
    final paymentAvailable = AppEnvironment.useDemoData;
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

    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Commander')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            AppSpacing.s,
            AppSpacing.m,
            AppSpacing.l,
          ),
          children: [
            Text('Adresse de livraison', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              onTap: () => context.push(AppRoutes.addresses),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: address == null
                        ? Text(
                            'Aucune adresse sélectionnée',
                            style: t.bodyMedium?.copyWith(
                              color: AppColors.danger,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(address.label, style: t.titleSmall),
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
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.secondaryText,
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
            const SizedBox(height: AppSpacing.l),
            Text('Créneau de livraison', style: t.titleMedium),
            const SizedBox(height: AppSpacing.s),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Livrer à une date souhaitée'),
              value: cart.requestedTime != null,
              onChanged: cart.busy
                  ? null
                  : (scheduled) =>
                        scheduled ? chooseTime() : cart.setRequestedTime(null),
              subtitle: Text(
                cart.requestedTime == null
                    ? 'Au plus tôt, selon la disponibilité de la cuisine'
                    : Formatters.dateTime(cart.requestedTime!.toLocal()),
              ),
            ),
            if (cart.requestedTime != null)
              TextButton.icon(
                onPressed: chooseTime,
                icon: const Icon(Icons.calendar_month),
                label: const Text('Modifier la date et l’heure'),
              ),
            Text(
              'Heure de cet appareil : ${DateTime.now().timeZoneName}. La cuisine confirme le créneau au calcul du devis.',
              style: t.bodySmall,
            ),
            if (cart.quoteLoading)
              const LinearProgressIndicator(semanticsLabel: 'Calcul du devis'),
            if (cart.quoteError != null)
              AppNotice(message: cart.quoteError!, tone: AppNoticeTone.danger),
            if (!cart.quoteLoading && !cart.readyToPay)
              TextButton(
                onPressed: cart.refreshQuote,
                child: const Text('Recalculer le devis'),
              ),
            const SizedBox(height: AppSpacing.m),
            Text(
              'Récapitulatif (${cart.count} article(s))',
              style: t.titleMedium,
            ),
            const SizedBox(height: AppSpacing.s),
            AppCard(
              child: Column(
                children: [
                  ...cart.items.map(
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          FoodImage(
                            asset: i.imageAsset,
                            width: 44,
                            height: 44,
                            radius: AppRadius.sm,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${i.quantity}× ${i.productName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.titleSmall?.copyWith(fontSize: 14),
                                ),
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
                          Text(
                            Formatters.price(i.lineTotal),
                            style: t.labelLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 18),
                  SummaryRow(
                    label: 'Sous-total',
                    value: Formatters.price(cart.quote.subtotal),
                  ),
                  SummaryRow(
                    label: 'Livraison',
                    value: cart.quote.deliveryFee == 0
                        ? 'Offerte'
                        : Formatters.price(cart.quote.deliveryFee),
                  ),
                  SummaryRow(
                    label: 'Emballage',
                    value: Formatters.price(cart.quote.serviceFee),
                  ),
                  if (cart.quote.discount > 0)
                    SummaryRow(
                      label: 'Remise',
                      value: '- ${Formatters.price(cart.quote.discount)}',
                      valueColor: AppColors.success,
                    ),
                  const Divider(height: 18),
                  SummaryRow(
                    label: paymentAvailable
                        ? 'Total simulé'
                        : cart.quote.quoteId == null
                        ? 'Total indicatif'
                        : 'Total serveur',
                    value: Formatters.price(cart.quote.total),
                    emphasize: true,
                  ),
                ],
              ),
            ),
            if (cart.orderInstructions.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.m),
              AppCard(
                color: AppColors.surfaceSoft,
                child: Row(
                  children: [
                    const Icon(Icons.edit_note, color: AppColors.primaryDark),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(cart.orderInstructions, style: t.bodySmall),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.l),
            AppNotice(
              message: paymentAvailable
                  ? 'Aucune transaction réelle n\'est effectuée. Le paiement est entièrement simulé.'
                  : 'La disponibilité et le total sont confirmés par la cuisine. Le paiement est validé après confirmation du prestataire.',
              icon: Icons.info_outline,
              tone: paymentAvailable
                  ? AppNoticeTone.info
                  : AppNoticeTone.warning,
            ),
            const SizedBox(height: AppSpacing.m),
            if (paymentAvailable) const Center(child: DemoDataBadge()),
          ],
        ),
        bottomNavigationBar: StickyActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Total',
                      style: t.bodyMedium?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ),
                  Text(
                    Formatters.price(cart.quote.total),
                    style: t.titleLarge?.copyWith(fontSize: 20),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s + 4),
              ElevatedButton(
                onPressed: canPay
                    ? () => context.push(AppRoutes.payment)
                    : null,
                child: Text(
                  canPay
                      ? 'Choisir le paiement'
                      : cart.quoteLoading
                      ? 'Calcul du devis…'
                      : address == null
                      ? 'Sélectionne une adresse'
                      : !zoneServed
                      ? 'Zone non desservie'
                      : 'Devis à confirmer',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
