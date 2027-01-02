import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// Devis en cours, refusé ou à refaire.
class QuoteNotices extends StatelessWidget {
  const QuoteNotices({super.key, required this.cart, this.slotMissing = false});
  final CartController cart;
  final bool slotMissing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
    ],
  );
}

/// Les plats du devis, puis chaque montant jusqu'au total.
class QuoteSummary extends StatelessWidget {
  const QuoteSummary({super.key, required this.cart});
  final CartController cart;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final meals = cart.quote.includedMeals;
    // En grand texte, le prix passe sous le nom du plat.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    Widget price(CartItem i) => Text(
      Formatters.price(i.lineTotal),
      style: t.labelLarge?.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return AppCard(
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${i.quantity}× ${i.productName}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: t.titleSmall?.copyWith(fontSize: 14),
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
                        if (large) price(i),
                      ],
                    ),
                  ),
                  if (!large) ...[
                    const SizedBox(width: AppSpacing.s),
                    price(i),
                  ],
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
                : meals != null && meals.used > 0 && meals.deliveryIncluded
                ? 'Comprise'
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
              value: '- ${Formatters.price(cart.quote.discount)}',
              valueColor: AppColors.success,
            ),
          if (cart.quote.coveredAmount > 0)
            SummaryRow(
              label: 'Couvert par l’abonnement',
              value: '- ${Formatters.price(cart.quote.coveredAmount)}',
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
    );
  }
}

/// Combien de repas de l'abonnement employer ici ; rien sans abonnement.
class IncludedMealsCard extends StatelessWidget {
  const IncludedMealsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final meals = cart.includedMeals;
    if (meals == null) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final quiet = t.bodySmall?.copyWith(color: AppColors.secondaryText);
    // Pendant le calcul, un second appui partirait d'un nombre périmé.
    final ready = !cart.quoteLoading && !cart.busy;
    String s(int count) => count > 1 ? 's' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Repas inclus', style: t.titleSmall),
                        Text(
                          meals.reason ??
                              '${meals.used} utilisé${s(meals.used)} sur ${meals.available} disponible${s(meals.available)}',
                          style: quiet,
                        ),
                      ],
                    ),
                  ),
                ),
                if (meals.reason == null) ...[
                  IconButton(
                    tooltip: 'Un repas de moins',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: ready && meals.used > 0
                        ? () => cart.setIncludedMeals(meals.used - 1)
                        : null,
                  ),
                  IconButton(
                    tooltip: 'Un repas de plus',
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: ready && meals.used < meals.max
                        ? () => cart.setIncludedMeals(meals.used + 1)
                        : null,
                  ),
                ],
              ],
            ),
            if (meals.reason != null && cart.coupon != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: ready ? cart.removeCoupon : null,
                  child: const Text('Retirer le code et utiliser mes repas'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
