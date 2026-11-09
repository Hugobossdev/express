import 'order_models.dart';

enum PaymentMode { simulation, redirect, unavailable }

class PaymentOptions {
  const PaymentOptions({
    required this.provider,
    required this.mode,
    this.environment = PaymentEnvironment.unknown,
    this.cashOnDelivery = false,
  });
  final String provider;
  final PaymentMode mode;
  final PaymentEnvironment environment;

  /// Cash on delivery allowed by the server configuration (EXPRESS).
  final bool cashOnDelivery;
  bool get online => mode != PaymentMode.unavailable;
}

/// Wire value of the cash-on-delivery payment method.
const kCashOnDelivery = 'cash';

/// Label of a cash-on-delivery order, as built from the Core API order.
const kCashOnDeliveryLabel = 'Espèces à la livraison';

sealed class PaymentLaunch {
  const PaymentLaunch();
}

class RedirectPayment extends PaymentLaunch {
  const RedirectPayment(
    this.url, {
    this.environment = PaymentEnvironment.unknown,
  });
  final Uri url;
  final PaymentEnvironment environment;
}

class SimulationPayment extends PaymentLaunch {
  const SimulationPayment({
    required this.id,
    required this.amount,
    required this.currency,
  });
  final String id;
  final int amount;
  final String currency;
}

/// A session-local financial attempt. Its wire payload is immutable until resolved.
class OrderCreationAttempt {
  OrderCreationAttempt({
    required this.key,
    required Map<String, dynamic> body,
    required List<OrderItem> items,
  }) : body = Map.unmodifiable(body),
       items = List.unmodifiable(items);
  final String key;
  final Map<String, dynamic> body;
  final List<OrderItem> items;
  DemoOrder? order;
}
