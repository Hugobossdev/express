import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/theme.dart';

/// Server remains responsible for payment eligibility and cancellation rules.
class OrderActions extends StatelessWidget {
  const OrderActions({super.key, required this.order});
  final DemoOrder order;

  Future<void> _resume(BuildContext context) async {
    final controller = context.read<OrderController>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final uri = await controller.resumePayment(order.id);
      if (!context.mounted) return;
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Impossible d’ouvrir le paiement. Réessaie.');
      }
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _cancel(BuildContext context) async {
    final controller = context.read<OrderController>();
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cette commande ?'),
        content: const Text(
          'Le serveur vérifiera que la préparation et la livraison n’ont pas commencé. Un remboursement éventuel sera traité séparément.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Conserver'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmer l’annulation'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await controller.cancelOrder(
        order.id,
        'Annulation demandée par le client depuis Express',
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Commande annulée. Consulte le statut du paiement pour le remboursement.',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (order.isTerminated || order.status == OrderStatus.unknown)
      return const SizedBox.shrink();
    final busy = context.watch<OrderController>().actionInProgress(order.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!AppEnvironment.useDemoData &&
            order.paymentStatus == PaymentStatus.pending)
          OutlinedButton.icon(
            onPressed: busy ? null : () => _resume(context),
            icon: const Icon(Icons.payment_outlined),
            label: const Text('Reprendre le paiement sécurisé'),
          ),
        if ((order.productionStatus == ProductionStatus.queued ||
                order.productionStatus == ProductionStatus.notStarted) &&
            order.deliveryStatus == DeliveryStatus.waiting)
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
