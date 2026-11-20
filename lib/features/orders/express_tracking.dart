import 'package:miadounou/core/models/order_models.dart';

/// Visual progression of an EXPRESS order, aligned on the Core API customer
/// statuses (`customerStatus`). `pending_payment` is shown apart, before step 0.
const List<(String, String)> kExpressSteps = [
  ('confirmed', 'Commande confirmée'),
  ('preparing', 'En préparation'),
  ('ready', 'Commande prête'),
  ('assigned_to_delivery', 'Livreur affecté'),
  ('picked_up', 'Commande récupérée'),
  ('on_the_way', 'Livreur en route'),
  ('delivered', 'Livrée'),
];

/// Server status first (fresh tracking, then order), local derivation only
/// when the server did not send one (demo data, older API).
String expressCustomerStatus(CustomerOrder order, TrackingSnapshot? tracking) {
  final server = tracking?.customerStatus ?? order.customerStatus;
  if (server != null && server.isNotEmpty) return server;
  if (order.orderStatus == OrderStatus.cancelled ||
      order.deliveryStatus == DeliveryStatus.cancelled) {
    return 'cancelled';
  }
  if (order.deliveryStatus == DeliveryStatus.failed ||
      order.deliveryStatus == DeliveryStatus.returnRequired) {
    return 'delivery_failed';
  }
  final ready =
      order.productionStatus == ProductionStatus.ready ||
      order.productionStatus == ProductionStatus.handedOff;
  return switch (order.timelineIndex) {
    < 0 => 'pending_payment',
    0 => 'confirmed',
    1 => ready ? 'ready' : 'preparing',
    2 => ready ? 'assigned_to_delivery' : 'preparing',
    3 => 'picked_up',
    4 => 'on_the_way',
    _ => 'delivered',
  };
}

/// Index in [kExpressSteps]; -1 before confirmation or for terminal failures.
int expressStepIndex(String customerStatus) =>
    kExpressSteps.indexWhere((step) => step.$1 == customerStatus);

String expressStatusLabel(String customerStatus) => switch (customerStatus) {
  'pending_payment' => 'En attente de paiement',
  'cancelled' => 'Commande annulée',
  'delivery_failed' => 'Échec de livraison',
  _ =>
    kExpressSteps
            .where((step) => step.$1 == customerStatus)
            .map((step) => step.$2)
            .firstOrNull ??
        'Statut en cours de mise à jour',
};

String vehicleLabel(String? vehicleType) => switch (vehicleType) {
  'MOTORCYCLE' => 'Moto',
  'BICYCLE' => 'Vélo',
  'CAR' => 'Voiture',
  'SCOOTER' => 'Scooter',
  null => 'Véhicule non précisé',
  _ => 'Véhicule',
};

/// Age of the last courier position; flagged as stale after 2 minutes so an
/// old point is never presented as the current one.
bool positionIsStale(DateTime? recordedAt, {DateTime? now}) =>
    recordedAt != null &&
    (now ?? DateTime.now()).difference(recordedAt) > const Duration(minutes: 2);

/// Late when the server logged a delay alert, or, should that alert job not
/// run, when an as-soon-as-possible order is still open two hours after it
/// was placed (well beyond any Express preparation plus delivery time).
bool expressOrderLate(
  CustomerOrder order,
  TrackingSnapshot? tracking,
  String status,
  DateTime now,
) =>
    !order.isTerminated &&
    status != 'pending_payment' &&
    ((tracking?.late ?? false) ||
        (order.slot == null &&
            now.difference(order.createdAt) > const Duration(hours: 2)));

/// Customer message for a failed delivery: the reason, then what happens next.
/// An absent or unknown reason reads as "other".
String deliveryFailureMessage(String? reason, {required bool cash}) {
  final why = switch (reason) {
    'CUSTOMER_UNREACHABLE' => 'Le livreur n’a pas pu te joindre.',
    'ADDRESS_ISSUE' => 'Le livreur n’a pas trouvé l’adresse.',
    'DAMAGED_ORDER' => 'La commande a été abîmée pendant la livraison.',
    _ => 'La livraison n’a pas pu aboutir.',
  };
  final next = cash
      ? 'Ta commande est annulée, rien ne t’a été encaissé.'
      : 'Notre équipe va te contacter pour la suite.';
  return '$why $next';
}
