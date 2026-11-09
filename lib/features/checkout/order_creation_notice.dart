import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/order_controller.dart';
import '../../nav.dart';
import '../../shared/widgets/accessible_actions.dart';
import '../../shared/widgets/app_state_views.dart';
import '../../theme.dart';

/// Recovery is reachable even with an empty cart or an unavailable/expired quote.
class OrderCreationNotice extends StatelessWidget {
  const OrderCreationNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final attempt = context.watch<OrderController?>()?.creationAttempt;
    if (attempt == null) return const SizedBox.shrink();
    final id = attempt.order?.id;
    return AccessibleActions(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppNotice(
              title: id == null
                  ? 'Création non confirmée'
                  : 'Commande enregistrée',
              foregroundColor: AccessibleActions.action,
              message: id == null
                  ? 'Une tentative reste à vérifier. Tu peux la reprendre même si le devis a expiré.'
                  : 'Reprends cette commande pour vérifier le paiement et la mise à jour du panier.',
            ),
            const SizedBox(height: AppSpacing.s),
            ElevatedButton(
              onPressed: () => context.push(
                id == null
                    ? AppRoutes.payment
                    : '${AppRoutes.payment}?commande=${Uri.encodeQueryComponent(id)}',
              ),
              child: Text(
                id == null ? 'Vérifier la création' : 'Reprendre la commande',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
