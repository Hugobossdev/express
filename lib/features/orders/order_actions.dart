import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:miadounou/nav.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/payment_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/theme.dart';

import '../../core/repositories/http_api_client.dart';
import '../../core/validation/user_error_message.dart';

/// Server remains responsible for payment eligibility and cancellation rules.
class OrderActions extends StatelessWidget {
  const OrderActions({super.key, required this.order});
  final CustomerOrder order;

  void _resume(BuildContext context) =>
      context.push('${AppRoutes.payment}?commande=${order.id}');

  /// Le serveur rembourse tout le montant payé, mais sans API fournisseur :
  /// l'équipe l'exécute à la main (aucun délai configuré, donc aucun promis).
  String _cancelledMessage() => switch (order.paymentStatus) {
    _ when order.isFree => 'Commande annulée.',
    PaymentStatus.paid || PaymentStatus.partiallyRefunded => 'Commande annulée. Ton remboursement est traité manuellement par notre équipe : le statut du paiement passera à « Remboursé » une fois effectué.',
    // Paiement en cours : un débit tardif ou incertain est signalé à la finance.
    PaymentStatus.processing => 'Commande annulée. Si ton compte a été débité, notre équipe vérifie et te rembourse.',
    _ => 'Commande annulée.',
  };

  Future<void> _cancel(BuildContext context) async {
    final controller = context.read<OrderController>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDialog(
      context,
      title: 'Annuler cette commande ?',
      message:
          'L’annulation n’est possible que si la préparation n’a pas commencé.${order.isFree ? '' : ' Si tu as déjà payé, le remboursement est traité ensuite.'}',
      cancelLabel: 'Conserver',
      confirmLabel: 'Confirmer l’annulation',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final message = _cancelledMessage();
    try {
      await controller.cancelOrder(
        order.id,
        'Annulation demandée par le client depuis Express',
      );
      messenger.showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(userErrorMessage(error))));
      // Paiement constaté chez SasPay au moment d'annuler : la commande est validée, on l'affiche.
      if (error is ApiException && error.code == 'PAYMENT_CONFIRMED') {
        try {
          await controller.refreshOrder(order.id);
        } catch (_) {
          // L'erreur d'actualisation est déjà conservée par le contrôleur.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (order.isTerminated) return const SizedBox.shrink();
    final busy = context.watch<OrderController>().actionInProgress(order.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cash on delivery: payment is collected by the driver, never resumed online.
        if (order.paymentStatus == PaymentStatus.pending &&
            order.paymentMethodLabel != kCashOnDeliveryLabel)
          OutlinedButton.icon(
            onPressed: busy ? null : () => _resume(context),
            icon: const Icon(Icons.payment_outlined),
            label: const Text('Reprendre le paiement'),
          ),
        if (order.customerCanCancel)
          TextButton.icon(
            onPressed: busy ? null : () => _cancel(context),
            icon: const Icon(Icons.cancel_outlined, color: AppColors.danger),
            label: const Text('Annuler la commande'),
          ),
        if (busy) const Center(child: CircularProgressIndicator()),
      ],
    );
  }
}
