import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/order_models.dart';

/// Same cases as the backend's `requiredCancelTier` customer tier.
CustomerOrder _order(
  OrderStatus status,
  ProductionStatus production, [
  DeliveryStatus delivery = DeliveryStatus.waiting,
]) => CustomerOrder(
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
  orderStatus: status,
  paymentStatus: PaymentStatus.pending,
  productionStatus: production,
  deliveryStatus: delivery,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  test('an unpaid order just created can be cancelled by the customer', () {
    expect(
      _order(
        OrderStatus.created,
        ProductionStatus.notStarted,
      ).customerCanCancel,
      isTrue,
    );
  });

  test('a paid order the kitchen has not accepted yet can be cancelled', () {
    expect(
      _order(
        OrderStatus.confirmed,
        ProductionStatus.notStarted,
      ).customerCanCancel,
      isTrue,
    );
  });

  test('once queued or later, only an operator can cancel', () {
    for (final production in [
      ProductionStatus.queued,
      ProductionStatus.preparing,
      ProductionStatus.ready,
    ]) {
      expect(
        _order(OrderStatus.confirmed, production).customerCanCancel,
        isFalse,
        reason: production.name,
      );
    }
    expect(
      _order(
        OrderStatus.fulfilling,
        ProductionStatus.preparing,
      ).customerCanCancel,
      isFalse,
    );
  });

  test('finished or failed orders cannot be cancelled', () {
    expect(
      _order(
        OrderStatus.cancelled,
        ProductionStatus.notStarted,
      ).customerCanCancel,
      isFalse,
    );
    expect(
      _order(
        OrderStatus.created,
        ProductionStatus.notStarted,
        DeliveryStatus.failed,
      ).customerCanCancel,
      isFalse,
    );
  });
}
