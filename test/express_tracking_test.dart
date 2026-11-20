import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/features/orders/express_tracking.dart';

CustomerOrder order({
  String? customerStatus,
  OrderStatus orderStatus = OrderStatus.confirmed,
  PaymentStatus payment = PaymentStatus.paid,
  ProductionStatus production = ProductionStatus.queued,
  DeliveryStatus delivery = DeliveryStatus.waiting,
}) => CustomerOrder(
  id: 'order',
  userId: 'synthetic',
  items: const [],
  address: Address(
    id: 'a',
    userId: 'synthetic',
    label: 'Maison',
    line1: 'Fixture',
    district: 'Centre',
    city: 'Ville',
    zoneId: 'z',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  ),
  subtotal: 1000,
  deliveryFee: 0,
  serviceFee: 0,
  paymentMethodLabel: 'PayDunya',
  orderStatus: orderStatus,
  paymentStatus: payment,
  productionStatus: production,
  deliveryStatus: delivery,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  customerStatus: customerStatus,
);

void main() {
  test(
    'server customer status wins over local derivation, tracking over order',
    () {
      final o = order(
        customerStatus: 'preparing',
        delivery: DeliveryStatus.delivered,
      );
      expect(expressCustomerStatus(o, null), 'preparing');
      const tracking = TrackingSnapshot(
        orderId: 'order',
        deliveryStatus: 'PICKED_UP',
        customerStatus: 'picked_up',
      );
      expect(expressCustomerStatus(o, tracking), 'picked_up');
    },
  );

  test(
    'ready is a distinct step and terminal failures leave the progression',
    () {
      expect(expressStepIndex('ready'), 2);
      expect(expressStepIndex('delivered'), kExpressSteps.length - 1);
      expect(expressStepIndex('pending_payment'), -1);
      expect(expressStepIndex('cancelled'), -1);
      expect(expressStepIndex('delivery_failed'), -1);
      expect(expressStatusLabel('delivery_failed'), 'Échec de livraison');
      expect(expressStatusLabel('assigned_to_delivery'), 'Livreur affecté');
    },
  );

  test('demo derivation keeps the monotonic EXPRESS order', () {
    expect(
      expressCustomerStatus(
        order(orderStatus: OrderStatus.created, payment: PaymentStatus.pending),
        null,
      ),
      'pending_payment',
    );
    expect(
      expressCustomerStatus(order(production: ProductionStatus.ready), null),
      'ready',
    );
    expect(
      expressCustomerStatus(
        order(
          production: ProductionStatus.preparing,
          delivery: DeliveryStatus.assigned,
        ),
        null,
      ),
      'preparing',
    );
    expect(
      expressCustomerStatus(
        order(
          production: ProductionStatus.ready,
          delivery: DeliveryStatus.assigned,
        ),
        null,
      ),
      'assigned_to_delivery',
    );
    expect(
      expressCustomerStatus(order(orderStatus: OrderStatus.cancelled), null),
      'cancelled',
    );
    expect(
      expressCustomerStatus(
        order(
          orderStatus: OrderStatus.fulfilling,
          delivery: DeliveryStatus.failed,
        ),
        null,
      ),
      'delivery_failed',
    );
  });

  test('a courier position older than two minutes is flagged stale', () {
    final now = DateTime(2026, 11, 8, 12);
    expect(
      positionIsStale(now.subtract(const Duration(seconds: 90)), now: now),
      isFalse,
    );
    expect(
      positionIsStale(now.subtract(const Duration(minutes: 3)), now: now),
      isTrue,
    );
    expect(positionIsStale(null, now: now), isFalse);
  });
}
