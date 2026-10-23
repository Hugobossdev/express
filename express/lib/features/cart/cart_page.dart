import 'cart_actions.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/theme.dart';

/// EX-17 — Panier interactif : quantités, suppression, édition, coupon, totaux.
class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final session = context.watch<SessionController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Mon panier'),
        actions: [
          if (!cart.isEmpty)
            TextButton(
              onPressed: cart.saving ? null : () => _confirmClear(context),
              child: const Text('Vider'),
            ),
        ],
      ),
      body: cart.loading
          ? const Center(child: CircularProgressIndicator())
          : cart.loadError != null
          ? AppStateMessage(
              icon: Icons.wifi_off,
              title: 'Panier indisponible',
              message: cart.loadError!,
              actionLabel: 'Réessayer',
              onAction: cart.init,
            )
          : cart.isEmpty
          ? AppStateMessage(
              icon: Icons.shopping_bag_outlined,
              title: 'Ton panier est vide',
              message: 'Ajoute des plats depuis l\'accueil ou compose ton repas sur mesure.',
              actionLabel: 'Découvrir le menu',
              onAction: () => context.go(AppRoutes.home),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.m,
                AppSpacing.s,
                AppSpacing.m,
                AppSpacing.l,
              ),
              children: [
                if (cart.saving) const LinearProgressIndicator(),
                ...cart.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                    child: AbsorbPointer(
                      absorbing: cart.saving,
                      child: CartItemCard(item: item),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
                const CouponField(),
                const SizedBox(height: AppSpacing.m),
                const CartInstructionsField(),
                const SizedBox(height: AppSpacing.m),
                AppCard(
                  child: Column(
                    children: [
                      SummaryRow(
                        label: 'Sous-total',
                        value: Formatters.price(cart.quote.subtotal),
                      ),
                      SummaryRow(
                        label: 'Livraison · ${session.zone.name}',
                        value: cart.quote.deliveryFee == 0
                            ? 'Offerte'
                            : Formatters.price(cart.quote.deliveryFee),
                        valueColor: cart.quote.deliveryFee == 0
                            ? AppColors.success
                            : null,
                      ),
                      SummaryRow(
                        label: 'Emballage',
                        value: Formatters.price(cart.quote.serviceFee),
                      ),
                      if (cart.quote.discount > 0)
                        SummaryRow(
                          label: 'Remise ${cart.coupon?.code ?? ''}',
                          value: '- ${Formatters.price(cart.quote.discount)}',
                          valueColor: AppColors.success,
                        ),
                      const Divider(height: 22),
                      SummaryRow(
                        label: AppEnvironment.useDemoData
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
                if (cart.allergenWarnings.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.m),
                  AppNotice(
                    title: 'Allergènes présents dans ce panier',
                    tone: AppNoticeTone.warning,
                    icon: Icons.warning_amber_rounded,
                    message: cart.allergenWarnings.join(', '),
                  ),
                ],
                const SizedBox(height: AppSpacing.m),
                if (AppEnvironment.useDemoData)
                  const Center(
                    child: DemoDataBadge(label: 'Prix et frais : simulation'),
                  ),
              ],
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : StickyActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${cart.count} article(s)',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppColors.secondaryText),
                        ),
                      ),
                      Text(
                        Formatters.price(cart.quote.total),
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontSize: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s + 4),
                  ElevatedButton(
                    onPressed: cart.readyForCheckout
                        ? () => context.push(AppRoutes.checkout)
                        : null,
                    child: const Text('Commander'),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Vider le panier ?'),
        content: const Text(
          'Tous les articles et personnalisations seront supprimés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Vider',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await performCartAction(
        context,
        () => context.read<CartController>().clear(),
      );
    }
  }
}

/// A cart line with image, composition, quantity stepper and edit action.
class CartItemCard extends StatelessWidget {
  const CartItemCard({super.key, required this.item});
  final CartItem item;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cart = context.read<CartController>();
    final product = context.read<CatalogController>().byId(item.productId);

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        await performCartAction(context, () => cart.removeItem(item.id));
        return false;
      },
      child: AppCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FoodImage(
                  asset: item.imageAsset,
                  width: 68,
                  height: 68,
                  radius: AppRadius.sm,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: t.titleSmall?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.summaryLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      if (item.note != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.edit_note,
                                size: 14,
                                color: AppColors.primaryDark,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  item.note!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.labelSmall?.copyWith(
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.price(item.lineTotal),
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s + 2),
            Row(
              children: [
                QuantityStepper(
                  value: item.quantity,
                  onChanged: (v) => performCartAction(
                    context,
                    () => cart.updateQuantity(item.id, v),
                  ),
                ),
                const Spacer(),
                if (product != null && product.configurable)
                  TextButton.icon(
                    onPressed: () async {
                      if (!await performCartAction(
                        context,
                        () => cart.removeItem(item.id),
                      )) {
                        return;
                      }
                      if (context.mounted)
                        context.push('${AppRoutes.builder}/${item.productId}');
                    },
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Modifier'),
                  ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.secondaryText,
                    size: 20,
                  ),
                  onPressed: () => performCartAction(
                    context,
                    () => cart.removeItem(item.id),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Promo code input with validation feedback (EX-18).
class CouponField extends StatefulWidget {
  const CouponField({super.key});

  @override
  State<CouponField> createState() => _CouponFieldState();
}

class _CouponFieldState extends State<CouponField> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    final t = Theme.of(context).textTheme;

    if (cart.coupon != null) {
      return AppCard(
        color: AppColors.success.withValues(alpha: 0.08),
        child: Row(
          children: [
            const Icon(Icons.verified_outlined, color: AppColors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cart.coupon!.code, style: t.titleSmall),
                  Text(
                    cart.coupon!.label,
                    style: t.bodySmall?.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: context.read<CartController>().removeCoupon,
              child: const Text('Retirer'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  hintText: 'Code promo (ex. MIA10)',
                  prefixIcon: Icon(
                    Icons.local_offer_outlined,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.s),
            SizedBox(
              height: 54,
              child: OutlinedButton(
                onPressed: cart.couponLoading
                    ? null
                    : () => context.read<CartController>().applyCoupon(
                        _controller.text,
                      ),
                child: cart.couponLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Appliquer'),
              ),
            ),
          ],
        ),
        if (cart.couponError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              cart.couponError!,
              style: t.bodySmall?.copyWith(color: AppColors.danger),
            ),
          ),
      ],
    );
  }
}

/// Order-level instructions for the kitchen / courier.
class CartInstructionsField extends StatefulWidget {
  const CartInstructionsField({super.key});

  @override
  State<CartInstructionsField> createState() => _CartInstructionsFieldState();
}

class _CartInstructionsFieldState extends State<CartInstructionsField> {
  late final TextEditingController _controller = TextEditingController(
    text: context.read<CartController>().orderInstructions,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    maxLength: 160,
    maxLines: 2,
    onChanged: context.read<CartController>().setOrderInstructions,
    decoration: const InputDecoration(
      labelText: 'Instructions particulières (optionnel)',
      hintText: 'Ex. appeler en arrivant, portail bleu',
      counterText: '',
      alignLabelWithHint: true,
    ),
  );
}
