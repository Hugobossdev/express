import 'package:flutter/material.dart';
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

/// Available demo delivery slots.
const List<String> kDeliverySlots = [
  'Au plus vite (~35 min)',
  'Aujourd\'hui 12h00 – 12h30',
  'Aujourd\'hui 13h00 – 13h30',
  'Aujourd\'hui 19h00 – 19h30',
  'Demain 12h00 – 12h30',
];

/// EX-22 — Checkout : adresse, créneau, récapitulatif, paiement.
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final address = session.selectedAddress;
    final zoneServed = session.zone.served;
    final slot = cart.deliverySlot;
    if (address != null && cart.addressId != address.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.read<CartController>().setAddress(address);
      });
    }
    final paymentAvailable = AppEnvironment.useDemoData;
    final canPay =
        cart.readyForCheckout &&
        !cart.isEmpty &&
        address != null &&
        zoneServed &&
        slot != null &&
        (!cart.items.any((item) => item.requiresSchedule) ||
            cart.requestedTime != null) &&
        (paymentAvailable || cart.quote.quoteId != null);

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

    return Scaffold(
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
          if (AppEnvironment.useDemoData)
            ...kDeliverySlots.map(
              (s) => RadioListTile<String>(
                value: s,
                // ignore: deprecated_member_use
                groupValue: slot,
                activeColor: AppColors.primary,
                contentPadding: EdgeInsets.zero,
                title: Text(s, style: t.bodyMedium),
                // ignore: deprecated_member_use
                onChanged: (v) => context.read<CartController>().setSlot(v),
              ),
            ),
          if (!AppEnvironment.useDemoData) ...[
            if (cart.items.any((item) => item.requiresSchedule))
              const AppNotice(
                message: 'Choisis une date pour ton gâteau. Le délai de préparation et de livraison sera vérifié avant le paiement.',
                tone: AppNoticeTone.warning,
              ),
            if (!cart.items.any((item) => item.requiresSchedule))
              RadioGroup<bool>(
                groupValue: slot != null && cart.requestedTime == null,
                onChanged: (_) => cart.setRequestedTime(null),
                child: const RadioListTile<bool>(
                  value: true,
                  title: Text('Au plus vite'),
                  subtitle: Text('Délai selon la préparation et la livraison.'),
                ),
              ),
            ListTile(
              title: Text(
                cart.requestedTime == null
                    ? 'Choisir une date et une heure'
                    : slot!,
              ),
              subtitle: const Text(
                'Heure locale du téléphone. Demande validée par le serveur selon les délais de préparation.',
              ),
              trailing: const Icon(Icons.calendar_month),
              onTap: () async {
                final epoch = cart.accountEpoch;
                final now = DateTime.now();
                final day = await showDatePicker(
                  context: context,
                  initialDate: cart.requestedTime?.isAfter(now) == true
                      ? cart.requestedTime!
                      : now,
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 180)),
                );
                if (day == null || !context.mounted) return;
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay.fromDateTime(
                    cart.requestedTime ?? now,
                  ),
                );
                if (time == null ||
                    !context.mounted ||
                    !cart.isCurrentAccount(epoch)) {
                  return;
                }
                await cart.setRequestedTime(
                  DateTime(
                    day.year,
                    day.month,
                    day.day,
                    time.hour,
                    time.minute,
                  ),
                );
              },
            ),
            if (cart.quoteError != null)
              AppNotice(message: cart.quoteError!, tone: AppNoticeTone.danger),
          ],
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
                : 'Le serveur valide la date, les prix et la disponibilité. Le paiement se poursuit sur la page sécurisée du prestataire.',
            icon: Icons.info_outline,
            tone: paymentAvailable ? AppNoticeTone.info : AppNoticeTone.warning,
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
              onPressed: canPay ? () => context.push(AppRoutes.payment) : null,
              child: Text(
                canPay
                    ? 'Choisir le paiement'
                    : address == null
                    ? 'Sélectionne une adresse'
                    : !zoneServed
                    ? 'Zone non desservie'
                    : slot == null
                    ? 'Choisis un créneau'
                    : 'Devis indisponible',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
