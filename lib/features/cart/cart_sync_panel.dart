import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:provider/provider.dart';

import '../../core/state/cart_controller.dart';

class CartSyncPanel extends StatelessWidget {
  const CartSyncPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartController>();
    Future<void> choose(CartChoice value) async {
      try {
        await cart.resolve(value);
      } catch (_) {}
    }

    // Before the first answer the page shows placeholders, never a blank.
    if (cart.busy ||
        (!cart.initialized && cart.syncError == null && !cart.needsChoice)) {
      return Semantics(
        label: 'Synchronisation du panier',
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: CatalogSkeleton(itemCount: 2),
        ),
      );
    }
    return AccessibleActions(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cart.guestRejectedNotice != null)
              AppNotice(
                tone: AppNoticeTone.danger,
                icon: Icons.error_outline,
                message: cart.guestRejectedNotice!,
              ),
            if (cart.syncError != null) ...[
              AppNotice(
                tone: AppNoticeTone.danger,
                icon: Icons.error_outline,
                message: cart.syncError!,
              ),
              TextButton(
                onPressed: cart.hasPendingMutation
                    ? cart.retryPending
                    : cart.reload,
                child: Text(
                  cart.hasPendingMutation
                      ? 'Vérifier l’enregistrement'
                      : 'Recharger le panier du compte',
                ),
              ),
            ],
            if (cart.needsChoice && !cart.hasPendingMutation) ...[
              Text(
                'Deux paniers à réunir',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Tu as ajouté des articles avant la connexion. Choisis comment les retrouver avec ceux de ton compte.',
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => choose(CartChoice.merge),
                child: const Text('Fusionner les deux paniers'),
              ),
              OutlinedButton(
                onPressed: () => choose(CartChoice.account),
                child: const Text('Conserver le panier du compte'),
              ),
              TextButton(
                onPressed: () => choose(CartChoice.guest),
                child: const Text('Remplacer par mes nouveaux articles'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
