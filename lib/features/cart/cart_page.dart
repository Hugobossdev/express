import 'package:miadounou/shared/widgets/confirm_dialog.dart';

import '../checkout/order_creation_notice.dart';
import '../groups/group_entry.dart';
import 'cart_sync_panel.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/shared/widgets/motion.dart';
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
              style: TextButton.styleFrom(
                foregroundColor: AppColors.secondaryText,
              ),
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
                ? GroupEntry.above(
                    AppStateMessage(
                      icon: Icons.shopping_bag_outlined,
                      title: 'Ton panier est vide',
                      message: 'Ajoute des plats depuis l\'accueil ou compose ton repas sur mesure.',
                      actionLabel: 'Découvrir le menu',
                      onAction: () => context.go(AppRoutes.home),
                    ),
                  )
                : EntranceGroup(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.m,
                        AppSpacing.s,
                        AppSpacing.m,
                        AppSpacing.l,
                      ),
                      children: [
                        if (cart.busy) const LinearProgressIndicator(),
                        const GroupEntry(),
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
                        for (final (index, item) in cart.items.indexed)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.s + 4,
                            ),
                            child: EntranceItem(
                              index: index,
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
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Récapitulatif',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: AppSpacing.s),
                              if (cart.accepted != null)
                                SummaryRow(
                                  label: 'Préparé par',
                                  value: cart.accepted!.kitchenName,
                                ),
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
                              if (cart.quote.coveredAmount > 0)
                                SummaryRow(
                                  label: 'Couvert par l’abonnement',
                                  value:
                                      '- ${Formatters.price(cart.quote.coveredAmount)}',
                                  valueColor: AppColors.success,
                                ),
                              const Divider(height: 22),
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
                        if (cart.allergenWarnings.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.m),
                          AppNotice(
                            title: 'Allergènes présents dans ce panier',
                            tone: AppNoticeTone.warning,
                            icon: Icons.warning_amber,
                            message: cart.allergenWarnings.join(', '),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.m),
                      ],
                    ),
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
                  if (checkoutBlockedReason(cart) case final reason?) ...[
                    const SizedBox(height: AppSpacing.s),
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
                              reason,
                              key: const ValueKey('checkout-blocked-reason'),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.text),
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
                              '${cart.count} article${cart.count > 1 ? 's' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: AppColors.secondaryText),
                            ),
                            // The total rolls up or down with the change.
                            RollingAmount(
                              value: cart.quote.total,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  Formatters.price(cart.quote.total),
                                  maxLines: 1,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        fontSize: 20,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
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
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Vider le panier ?',
      message: 'Tous les articles et personnalisations seront supprimés.',
      confirmLabel: 'Vider',
      destructive: true,
    );
    if (confirmed && context.mounted) {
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
      confirmDismiss: (_) => removeCartItemWithUndo(context, item),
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
                  width: 80,
                  height: 80,
                  radius: AppRadius.md,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: t.titleSmall?.copyWith(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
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
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.edit_note,
                                size: 14,
                                color: AppColors.secondaryText,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  item.note!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: t.labelMedium?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        Formatters.price(item.lineTotal),
                        style: t.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _LineNotices(notices: item.provenance.notices),
            if (cart.incompatible(item))
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.s),
                child: AppNotice(
                  tone: AppNoticeTone.warning,
                  message: 'Cet article appartient à une autre cuisine ou doit être revalidé pour cette zone.',
                ),
              ),
            const SizedBox(height: AppSpacing.s),
            // On a narrow phone the actions move under the quantity instead
            // of being squeezed beside it.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 4,
                children: [
                  QuantityStepper(
                    value: item.quantity,
                    // One save at a time: a tap during a save would be refused.
                    onChanged: cart.busy || cart.hasPendingMutation
                        ? null
                        : (v) => runCartAction(
                            context,
                            () => cart.updateQuantity(item.id, v),
                          ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.text,
                          ),
                          icon: const Icon(Icons.tune, size: 16),
                          label: const Text('Modifier'),
                        ),
                      if (product != null && product.isFormula)
                        IconButton(
                          tooltip: 'Dupliquer et modifier',
                          icon: const Icon(
                            Icons.copy_all_outlined,
                            color: AppColors.secondaryText,
                            size: 22,
                          ),
                          onPressed: cart.busy || cart.hasPendingMutation
                              ? null
                              : () => context.push(
                                  AppRoutes.configure(
                                    product,
                                    cartItemId: item.id,
                                    duplicate: true,
                                  ),
                                ),
                        ),
                      IconButton(
                        tooltip: 'Retirer du panier',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.secondaryText,
                          size: 22,
                        ),
                        onPressed: cart.busy
                            ? null
                            : () => removeCartItemWithUndo(context, item),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The checks still open on a cart line (price, allergens, test stock),
/// said in full on one quiet row instead of a boxed notice per article.
class _LineNotices extends StatelessWidget {
  const _LineNotices({required this.notices});
  final List<String> notices;

  @override
  Widget build(BuildContext context) {
    if (notices.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 16, color: AppColors.warning),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              notices.join(' '),
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.warning),
            ),
          ),
        ],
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

    final field = TextField(
      controller: _controller,
      textCapitalization: TextCapitalization.characters,
      decoration: const InputDecoration(
        hintText: 'Code promo',
        prefixIcon: Icon(
          Icons.local_offer_outlined,
          color: AppColors.secondaryText,
        ),
      ),
    );
    final apply = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
        onPressed: cart.couponLoading
            ? null
            : () =>
                  context.read<CartController>().applyCoupon(_controller.text),
        child: cart.couponLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Appliquer'),
      ),
    );
    // En grand texte, le bouton passe sous le champ.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (large) ...[
          field,
          const SizedBox(height: AppSpacing.s),
          apply,
        ] else
          Row(
            children: [
              Expanded(child: field),
              const SizedBox(width: AppSpacing.s),
              apply,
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

/// Why the « Commander » action is unavailable, or null when it is enabled.
/// Each blocking state gets its own sentence so the disabled button is never
/// left unexplained.
String? checkoutBlockedReason(CartController cart) {
  if (cart.needsChoice) {
    return 'Choisis d’abord le panier à conserver.';
  }
  if (cart.syncError != null) {
    return 'Le panier n’est pas synchronisé. Réessaie l’enregistrement.';
  }
  if (!cart.contextAvailable) {
    return 'Choisis une zone de livraison desservie pour commander.';
  }
  if (cart.hasIncompatibleItems) {
    return 'Certains articles viennent d’une cuisine qui ne dessert pas ta '
        'zone. Retire-les pour commander.';
  }
  if (cart.busy) return 'Mise à jour du panier en cours…';
  return null;
}

/// Removes [item] and offers to put it back for a few seconds. Returns
/// whether the line was removed (used by the swipe gesture).
Future<bool> removeCartItemWithUndo(BuildContext context, CartItem item) async {
  final cart = context.read<CartController>();
  final messenger = ScaffoldMessenger.of(context);
  final index = cart.items.indexWhere((i) => i.id == item.id);
  var removed = false;
  await runCartAction(context, () async {
    await cart.removeItem(item.id);
    removed = true;
  });
  if (!removed) return false;
  HapticFeedback.selectionClick();
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('${item.productName} retiré du panier.'),
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () async {
            try {
              await cart.restoreItem(item, index < 0 ? 0 : index);
            } catch (e) {
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    e is ApiException ? e.message : 'L’article n’a pas pu être remis. Ajoute-le à nouveau.',
                  ),
                ),
              );
            }
          },
        ),
      ),
    );
  return true;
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
