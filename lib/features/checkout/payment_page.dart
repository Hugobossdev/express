import 'package:flutter/material.dart';

import '../orders/order_tracking_page.dart';
import 'server_payment_page.dart';

/// EX-23 — Paiement. Payments are always created and confirmed by the server.
class PaymentPage extends StatelessWidget {
  const PaymentPage({super.key, this.orderId});
  final String? orderId;

  @override
  Widget build(BuildContext context) => ServerPaymentPage(orderId: orderId);
}

/// EX-25 — Confirmation de commande: the live order detail is the confirmation.
class OrderConfirmedPage extends StatelessWidget {
  const OrderConfirmedPage({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) => OrderDetailPage(orderId: orderId);
}
