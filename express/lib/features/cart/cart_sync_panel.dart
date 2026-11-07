import '../../shared/widgets/accessible_actions.dart';

import 'package:flutter/material.dart';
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

    if (cart.busy) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(
          semanticsLabel: 'Synchronisation du panier',
        ),
      );
    }
    return AccessibleActions(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (cart.syncError != null) ...[
              Text(
                cart.syncError!,
                style: TextStyle(color: AccessibleActions.error),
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
