import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/utils/formatters.dart';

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

/// How a customer status reads at a glance (badge colour).
enum ExpressTone { waiting, progress, success, problem }

ExpressTone expressStatusTone(String customerStatus) =>
    switch (customerStatus) {
      'delivered' => ExpressTone.success,
      'cancelled' || 'delivery_failed' => ExpressTone.problem,
      'pending_payment' => ExpressTone.waiting,
      _ => ExpressTone.progress,
    };

/// One sentence that explains the current wait, from the real server axes
/// only. Null when the status needs no explanation (finished orders).
String? expressStatusDetail(
  CustomerOrder order,
  TrackingSnapshot? tracking,
  String customerStatus,
) {
  final courier = tracking?.courierFirstName?.isNotEmpty == true
      ? tracking!.courierFirstName!
      : 'Ton livreur';
  final rawDelivery = tracking?.deliveryStatus.isNotEmpty == true
      ? tracking!.deliveryStatus
      : order.rawDeliveryStatus;
  return switch (customerStatus) {
    'pending_payment' => 'Ta commande sera transmise à la cuisine dès que le paiement sera confirmé.',
    'confirmed' when order.productionStatus == ProductionStatus.notStarted =>
      'La cuisine vérifie ta commande avant de la lancer.',
    'confirmed' when order.slot != null =>
      'Commande acceptée. Livraison programmée : ${order.slot}.',
    'confirmed' => 'La cuisine a accepté ta commande, elle va être préparée.',
    'preparing' => 'Tes plats sont en préparation.',
    'ready'
        when order.deliveryStatus == DeliveryStatus.waiting ||
            order.deliveryStatus == DeliveryStatus.offered =>
      'Ta commande est prête. Nous cherchons un livreur.',
    'ready' => 'Ta commande est prête.',
    'assigned_to_delivery' when rawDelivery == 'AT_PICKUP' =>
      '$courier est à la cuisine et récupère ta commande.',
    'assigned_to_delivery' => '$courier se rend à la cuisine.',
    'picked_up' => '$courier a récupéré ta commande.',
    'on_the_way' when rawDelivery == 'ARRIVED' => '$courier est à ton adresse.',
    'on_the_way' => '$courier est en route vers toi.',
    _ => null,
  };
}

/// Arrival line for the status card, from the server forecast only:
/// "Livrée à 12h52", "Arrivée estimée : 12h45–12h55" (a range, since the
/// forecast is not a measurement), or "Heure prévue dépassée (12h45)".
/// Null when the server sent no forecast (awaiting acceptance, scheduled…).
String? expressArrivalText(
  TrackingSnapshot? tracking,
  String customerStatus,
  DateTime now,
) {
  if (customerStatus == 'delivered') {
    final at = tracking?.deliveredAt;
    return at == null ? null : 'Livrée à ${Formatters.time(at)}';
  }
  final planned = tracking?.estimatedDeliveryAt;
  if (planned == null || expressStepIndex(customerStatus) < 0) return null;
  // Round down to 5 minutes so the range reads like a promise, not a clock.
  final local = planned.toLocal();
  final from = local.subtract(
    Duration(minutes: local.minute % 5, seconds: local.second),
  );
  final to = from.add(const Duration(minutes: 10));
  if (now.isAfter(to)) {
    return 'Heure prévue dépassée (${Formatters.time(from)})';
  }
  return 'Arrivée estimée : ${Formatters.time(from)}–${Formatters.time(to)}';
}
