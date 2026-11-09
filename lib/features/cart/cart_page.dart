import '../../shared/widgets/data_notices.dart';
import '../checkout/order_creation_notice.dart';
import 'cart_sync_panel.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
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
              onPressed: () => _confirmClear(context),
              child: const Text('Vider'),
            ),
        ],
      ),
      body: Column(
        children: [
          const OrderCreationNotice(),
          Expanded(
            child:
                !cart.initialized || cart.needsChoice || cart.syncError != null
                ? const SingleChildScrollView(child: CartSyncPanel())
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
                      if (cart.busy) const LinearProgressIndicator(),
                      if (cart.quoteError != null) ...[
                        AppNotice(
                          tone: AppNoticeTone.warning,
                          title: 'Devis non confirmé',
                          message: cart.quoteError!,
                        ),
                        TextButton(
                          onPressed: cart.quoteLoading
                              ? null
                              : cart.refreshQuote,
                          child: const Text('Recalculer le devis'),
                        ),
                      ],
                      if (cart.hasIncompatibleItems) ...[
                        const AppNotice(
                          tone: AppNoticeTone.warning,
                          message: 'Certains articles doivent être revalidés pour cette zone. Ils sont conservés dans le panier.',
                        ),
                        TextButton(
                          onPressed: cart.busy
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  final products = context
                                      .read<CatalogController>()
                                      .products;
                                  try {
                                    final left = await cart.revalidateContext(
                                      catalog: products,
                                    );
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          left == 0
                                              ? 'Articles revalidés pour cette zone.'
                                              : left == 1
                                              ? '1 article n’est pas proposé par cette cuisine : retire-le ou change de zone.'
                                              : '$left articles ne sont pas proposés par cette cuisine : retire-les ou change de zone.',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    if (cart.syncError != null) return;
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          e is ApiException ? e.message : 'Impossible de revalider les articles. Réessaie.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: const Text('Revalider les articles'),
                        ),
                      ],
                      ...cart.items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.s + 4,
                          ),
                          child: CartItemCard(item: item),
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
                              label: session.zone.id.isEmpty
                                  ? 'Livraison'
                                  : 'Livraison · ${session.zone.name}',
                              value: cart.quote.deliveryFee == 0
                                  ? (cart.quote.quoteId == null
                                        ? 'À confirmer'
                                        : 'Offerte')
                                  : Formatters.price(cart.quote.deliveryFee),
                              // Green only for an actual, quoted free delivery.
                              valueColor:
                                  cart.quote.deliveryFee == 0 &&
                                      cart.quote.quoteId != null
                                  ? AppColors.success
                                  : null,
                            ),
                            SummaryRow(
                              label: 'Emballage',
                              value: cart.quote.quoteId == null
                                  ? 'À confirmer'
                                  : Formatters.price(cart.quote.serviceFee),
                            ),
                            if (cart.quote.discount > 0)
                              SummaryRow(
                                label: 'Remise ${cart.coupon?.code ?? ''}',
                                value:
                                    '- ${Formatters.price(cart.quote.discount)}',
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
                          child: DemoDataBadge(
                            label: 'Prix et frais : simulation',
                          ),
                        ),
                    ],
                  ),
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
                          '${cart.count} article${cart.count > 1 ? 's' : ''}',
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
                    onPressed:
                        cart.busy ||
                            cart.needsChoice ||
                            cart.syncError != null ||
                            !cart.contextAvailable ||
                            cart.hasIncompatibleItems
                        ? null
                        : () => context.push(AppRoutes.checkout),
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
      await runCartAction(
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
        try {
          await cart.removeItem(item.id);
          return true;
        } catch (_) {
          return false;
        }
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
            ProvenanceNotice(provenance: item.provenance),
            if (cart.incompatible(item))
              const AppNotice(
                tone: AppNoticeTone.warning,
                message: 'Cet article appartient à une autre cuisine ou doit être revalidé pour cette zone.',
              ),
            const SizedBox(height: AppSpacing.s + 2),
            Row(
              children: [
                QuantityStepper(
                  value: item.quantity,
                  onChanged: (v) => runCartAction(
                    context,
                    () => cart.updateQuantity(item.id, v),
                  ),
                ),
                const Spacer(),
                if (product != null && !product.isCake)
                  TextButton.icon(
                    onPressed: cart.busy || cart.hasPendingMutation
                        ? null
                        : () => context.push(
                            AppRoutes.configure(
                              product,
                              variantId: item.variantId,
                              cartItemId: item.id,
                              quantity: item.quantity,
                            ),
                          ),
                    icon: const Icon(Icons.tune, size: 16),
                    label: const Text('Modifier'),
                  ),
                IconButton(
                  tooltip: 'Retirer du panier',
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.secondaryText,
                    size: 20,
                  ),
                  onPressed: cart.busy
                      ? null
                      : () => runCartAction(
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
        color: (cart.couponValidated ? AppColors.success : AppColors.warning)
            .withValues(alpha: 0.08),
        child: Row(
          children: [
            Icon(
              cart.couponValidated
                  ? Icons.verified_outlined
                  : Icons.edit_outlined,
              color: cart.couponValidated
                  ? AppColors.success
                  : AppColors.warning,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cart.coupon!.code, style: t.titleSmall),
                  Text(
                    cart.couponValidated
                        ? 'Remise validée · ${cart.coupon!.label}'
                        : 'Code saisi · validation au prochain devis',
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
                  hintText: 'Code promo',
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
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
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

/// Runs a cart mutation and tells the customer when it fails. Save failures
/// already replace the cart with [CartSyncPanel] via `syncError`, so only
/// errors raised before saving (pending sync, cart choice…) need a message.
Future<void> runCartAction(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (e) {
    if (!context.mounted) return;
    if (context.read<CartController>().syncError != null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          e is ApiException
              ? e.message
              : 'Le panier n’a pas pu être modifié. Réessaie.',
        ),
      ),
    );
  }
}
