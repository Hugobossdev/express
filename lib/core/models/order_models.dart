import 'package:flutter/foundation.dart';

import 'cart_models.dart';
import 'catalog_models.dart';
import 'payment_models.dart';

/// A signed-in device of the customer, as listed by `GET /me/sessions`.
@immutable
class AccountSession {
  const AccountSession({
    required this.id,
    required this.signedInAt,
    required this.lastActiveAt,
    required this.current,
  });

  final String id;
  final DateTime signedInAt;

  /// Last token renewal: at most about 15 minutes behind real activity.
  final DateTime lastActiveAt;
  final bool current;
}

@immutable
class AppUser {
  final String id;
  final String fullName;
  final String phone;
  final String? email;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Verified profile picture on the server; its image is read through
  /// a short signed link, never stored in the app.
  final String? avatarFileId;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.createdAt,
    required this.updatedAt,
    this.email,
    this.avatarFileId,
  });

  AppUser copyWith({String? fullName, String? phone, String? email}) => AppUser(
    id: id,
    fullName: fullName ?? this.fullName,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
    avatarFileId: avatarFileId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'fullName': fullName,
    'phone': phone,
    'email': email,
    'avatarFileId': avatarFileId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as String,
    fullName: json['fullName'] as String,
    phone: json['phone'] as String,
    email: json['email'] as String?,
    avatarFileId: json['avatarFileId'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}

@immutable
class DeliveryZone {
  final String? kitchenId;
  final String id;
  final String name;
  final String city;
  final bool served;
  final int deliveryFee;
  final int etaMinutes;

  const DeliveryZone({
    this.kitchenId,
    required this.id,
    required this.name,
    required this.city,
    required this.served,
    required this.deliveryFee,
    required this.etaMinutes,
  });

  /// Customers can only pick a zone whose kitchen has something to order.
  bool get orderable => served && kitchenId != null;
}

@immutable
class Address {
  final String id;
  final String userId;
  final String label;
  final String line1;
  final String district;
  final String city;
  final String zoneId;
  final String? instructions;
  final bool isDefault;
  final DateTime createdAt;
  final DateTime updatedAt;
  final double? latitude;
  final double? longitude;

  const Address({
    required this.id,
    required this.userId,
    required this.label,
    required this.line1,
    required this.district,
    required this.city,
    required this.zoneId,
    required this.createdAt,
    required this.updatedAt,
    this.instructions,
    this.latitude,
    this.longitude,
    this.isDefault = false,
    this.plannedMeals = 0,
  });

  /// Repas du planning livrés ici, qui perdraient leur adresse.
  final int plannedMeals;

  String get shortText => '$line1, $district';

  Address copyWith({
    String? label,
    String? line1,
    String? district,
    String? city,
    String? zoneId,
    String? instructions,
    bool? isDefault,
    double? latitude,
    double? longitude,
  }) => Address(
    id: id,
    userId: userId,
    label: label ?? this.label,
    line1: line1 ?? this.line1,
    district: district ?? this.district,
    city: city ?? this.city,
    zoneId: zoneId ?? this.zoneId,
    instructions: instructions ?? this.instructions,
    isDefault: isDefault ?? this.isDefault,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'label': label,
    'line1': line1,
    'district': district,
    'city': city,
    'zoneId': zoneId,
    'instructions': instructions,
    'isDefault': isDefault,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'lat': latitude,
    'lng': longitude,
  };

  factory Address.fromJson(Map<String, dynamic> json) => Address(
    id: json['id'] as String,
    userId: json['userId'] as String,
    label: json['label'] as String,
    line1: json['line1'] as String,
    district: json['district'] as String,
    city: json['city'] as String,
    zoneId: json['zoneId'] as String,
    instructions: json['instructions'] as String?,
    isDefault: json['isDefault'] as bool? ?? false,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    latitude: (json['lat'] as num?)?.toDouble(),
    longitude: (json['lng'] as num?)?.toDouble(),
  );
}

enum PaymentStatus {
  pending,
  processing,
  paid,
  failed,
  cancelled,
  partiallyRefunded,
  refunded,
  unknown,
}

enum ProductionStatus {
  notStarted,
  queued,
  preparing,
  ready,
  handedOff,
  cancelled,
  unknown,
}

enum DeliveryStatus {
  waiting,
  offered,
  assigned,
  toPickup,
  atPickup,
  pickedUp,
  onTheWay,
  delivered,
  cancelled,
  failed,
  returnRequired,
  unknown,
}

enum OrderStatus {
  created,
  confirmed,
  fulfilling,
  completed,
  cancelled,
  unknown,
}

extension PaymentStatusX on PaymentStatus {
  String get label => switch (this) {
    PaymentStatus.pending => 'Paiement en attente',
    PaymentStatus.processing => 'Paiement en cours',
    PaymentStatus.cancelled => 'Paiement annulé',
    PaymentStatus.partiallyRefunded => 'Partiellement remboursé',
    PaymentStatus.unknown => 'État du paiement inconnu',
    PaymentStatus.paid => 'Paiement confirmé',
    PaymentStatus.failed => 'Paiement échoué',
    PaymentStatus.refunded => 'Remboursé',
  };
}

extension ProductionStatusX on ProductionStatus {
  String get label => switch (this) {
    ProductionStatus.notStarted => 'Production non démarrée',
    ProductionStatus.handedOff => 'Remis au coursier',
    ProductionStatus.cancelled => 'Production annulée',
    ProductionStatus.unknown => 'État de production inconnu',
    ProductionStatus.queued => 'En file de production',
    ProductionStatus.preparing => 'En préparation',
    ProductionStatus.ready => 'Prêt',
  };
}

extension DeliveryStatusX on DeliveryStatus {
  String get label => switch (this) {
    DeliveryStatus.waiting => 'En attente de coursier',
    DeliveryStatus.offered => 'Mission proposée aux coursiers',
    DeliveryStatus.toPickup => 'Coursier vers la cuisine',
    DeliveryStatus.atPickup => 'Coursier arrivé en cuisine',
    DeliveryStatus.pickedUp => 'Colis retiré',
    DeliveryStatus.failed => 'Livraison en échec',
    DeliveryStatus.returnRequired => 'Retour requis',
    DeliveryStatus.unknown => 'État de livraison inconnu',
    DeliveryStatus.assigned => 'Coursier assigné',
    DeliveryStatus.onTheWay => 'En route',
    DeliveryStatus.delivered => 'Livré',
    DeliveryStatus.cancelled => 'Annulée',
  };
}

@immutable
class OrderItem {
  final String id;
  final String productName;
  final String imageAsset;
  final String details;
  final int unitPrice;
  final int quantity;
  final List<SelectedModifier> modifiers;
  final List<RemovableIngredient> removals;

  /// Commande de groupe : pour qui est ce plat.
  final String? memberName;

  /// Nul quand la réponse n'en dit rien (liste des commandes, ancien serveur).
  final bool? reviewable;
  final ({int rating, String status})? review;

  /// Le plat et ses choix, pour le refaire ; nul si la réponse n'en dit pas assez.
  final CartItem? dish;
  String? get reviewLabel => switch (review) {
    null => null,
    final r =>
      'Ta note : ${r.rating} sur 5${switch (r.status) {
        'PENDING' => ', en attente',
        'PUBLISHED' => ', publiée',
        'REJECTED' => ', non publiée',
        'HIDDEN' => ', masquée',
        _ => '',
      }}',
  };

  const OrderItem({
    required this.id,
    required this.productName,
    required this.imageAsset,
    required this.details,
    required this.unitPrice,
    required this.quantity,
    this.modifiers = const [],
    this.removals = const [],
    this.memberName,
    this.reviewable,
    this.review,
    this.dish,
  });

  int get lineTotal => unitPrice * quantity;

  Map<String, dynamic> toJson() => {
    'id': id,
    'productName': productName,
    'imageAsset': imageAsset,
    'details': details,
    'unitPrice': unitPrice,
    'quantity': quantity,
    'modifiers': modifiers.map((m) => m.toJson()).toList(),
    'removals': removals.map((r) => r.toJson()).toList(),
  };

  factory OrderItem.fromJson(Map<String, dynamic> json) => OrderItem(
    id: json['id'] as String,
    productName: json['productName'] as String,
    imageAsset: json['imageAsset'] as String,
    details: json['details'] as String? ?? '',
    unitPrice: (json['unitPrice'] as num).toInt(),
    quantity: (json['quantity'] as num).toInt(),
    modifiers: decodeJsonList(json['modifiers'], SelectedModifier.fromJson),
    removals: decodeJsonList(json['removals'], RemovableIngredient.fromJson),
  );

  factory OrderItem.fromCartItem(CartItem item) => OrderItem(
    id: item.id,
    productName: item.productName,
    imageAsset: item.imageAsset,
    details: item.summaryLine,
    unitPrice: item.unitPrice,
    quantity: item.quantity,
    modifiers: item.modifiers,
    removals: item.removals,
  );
}

// Legacy snapshots lack these lists: absent means empty. A malformed historical
// entry is skipped so one bad line never hides the whole order.
List<T> decodeJsonList<T>(Object? raw, T Function(Map<String, dynamic>) from) {
  final out = <T>[];
  for (final e in raw is List ? raw : const []) {
    if (e is! Map<String, dynamic>) continue;
    try {
      out.add(from(e));
    } on TypeError {
      continue;
    }
  }
  return out;
}

enum PaymentEnvironment { unknown, test, live }

@immutable
class CustomerOrder {
  final OrderStatus orderStatus;
  final int? serverTotal;
  final String? rawOrderStatus,
      rawPaymentStatus,
      rawProductionStatus,
      rawDeliveryStatus;
  final String id;
  final String userId;
  final List<OrderItem> items;
  final Address address;
  final int subtotal;
  final int deliveryFee;
  final int serviceFee;
  final int discount;

  /// Part des plats payée par l'abonnement.
  final int coveredAmount;

  /// Passée par le planning, avec l'accord du client.
  final bool automatic;

  /// Repas employés et rendus ; seulement sur une commande relue en détail.
  final ({int quantity, int returned})? includedMeals;
  final String paymentMethodLabel;
  final bool simulatedPayment;
  final PaymentEnvironment paymentEnvironment;
  final PaymentStatus paymentStatus;
  final ProductionStatus productionStatus;
  final DeliveryStatus deliveryStatus;
  final String? slot;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? paymentUrl;

  /// Customer status computed by the Core API (EXPRESS status manager).
  final String? customerStatus;

  const CustomerOrder({
    this.orderStatus = OrderStatus.created,
    this.serverTotal,
    this.rawOrderStatus,
    this.rawPaymentStatus,
    this.rawProductionStatus,
    this.rawDeliveryStatus,
    required this.id,
    required this.userId,
    required this.items,
    required this.address,
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    required this.paymentMethodLabel,
    required this.paymentStatus,
    required this.productionStatus,
    required this.deliveryStatus,
    required this.createdAt,
    required this.updatedAt,
    this.discount = 0,
    this.coveredAmount = 0,
    this.automatic = false,
    this.includedMeals,
    this.slot,
    this.paymentUrl,
    this.simulatedPayment = false,
    this.paymentEnvironment = PaymentEnvironment.unknown,
    this.customerStatus,
  });

  int get total =>
      serverTotal ??
      subtotal + deliveryFee + serviceFee - discount - coveredAmount;
  int get itemCount => items.fold(0, (s, i) => s + i.quantity);

  bool get isFree => paymentMethodLabel == kFreeOrderLabel;

  String get paymentLabel => isFree && coveredAmount > 0
      ? 'Compris dans ton abonnement'
      : paymentMethodLabel;

  /// Nothing was paid on a 0 F order, so nothing is refunded either.
  String get paymentStatusLabel => switch (paymentStatus) {
    PaymentStatus.paid when isFree => 'Rien à payer',
    PaymentStatus.refunded when isFree => 'Annulée, rien à rembourser',
    _ => paymentStatus.label,
  };

  bool get isTerminated =>
      orderStatus == OrderStatus.completed ||
      orderStatus == OrderStatus.cancelled ||
      deliveryStatus == DeliveryStatus.delivered ||
      deliveryStatus == DeliveryStatus.cancelled;

  /// Mirrors the backend's customer cancel tier (`requiredCancelTier` in
  /// backend/src/modules/commerce/express-order-status.ts): a customer may
  /// cancel an order that is only created, or confirmed but not yet accepted
  /// by the kitchen. Everything later needs an operator.
  bool get customerCanCancel {
    if (isTerminated ||
        deliveryStatus == DeliveryStatus.failed ||
        deliveryStatus == DeliveryStatus.returnRequired) {
      return false;
    }
    return orderStatus == OrderStatus.created ||
        (orderStatus == OrderStatus.confirmed &&
            productionStatus == ProductionStatus.notStarted);
  }

  int get timelineIndex {
    if (![
          OrderStatus.confirmed,
          OrderStatus.fulfilling,
          OrderStatus.completed,
        ].contains(orderStatus) ||
        ![
          PaymentStatus.paid,
          PaymentStatus.partiallyRefunded,
          PaymentStatus.refunded,
        ].contains(paymentStatus)) {
      return -1;
    }
    if (deliveryStatus == DeliveryStatus.delivered) return 5;
    if (deliveryStatus == DeliveryStatus.onTheWay) return 4;
    if (deliveryStatus == DeliveryStatus.pickedUp) return 3;
    if ([
      DeliveryStatus.assigned,
      DeliveryStatus.toPickup,
      DeliveryStatus.atPickup,
    ].contains(deliveryStatus)) {
      return 2;
    }
    if ([
      ProductionStatus.preparing,
      ProductionStatus.ready,
      ProductionStatus.handedOff,
    ].contains(productionStatus)) {
      return 1;
    }
    if ([
      OrderStatus.confirmed,
      OrderStatus.fulfilling,
      OrderStatus.completed,
    ].contains(orderStatus)) {
      return 0;
    }
    return -1;
  }

  CustomerOrder copyWith({
    PaymentEnvironment? paymentEnvironment,
    PaymentStatus? paymentStatus,
    ProductionStatus? productionStatus,
    DeliveryStatus? deliveryStatus,
  }) => CustomerOrder(
    orderStatus: orderStatus,
    serverTotal: serverTotal,
    rawOrderStatus: rawOrderStatus,
    rawPaymentStatus: rawPaymentStatus,
    rawProductionStatus: rawProductionStatus,
    rawDeliveryStatus: rawDeliveryStatus,
    id: id,
    userId: userId,
    items: items,
    address: address,
    subtotal: subtotal,
    deliveryFee: deliveryFee,
    serviceFee: serviceFee,
    discount: discount,
    coveredAmount: coveredAmount,
    automatic: automatic,
    includedMeals: includedMeals,
    paymentMethodLabel: paymentMethodLabel,
    simulatedPayment: simulatedPayment,
    paymentEnvironment: paymentEnvironment ?? this.paymentEnvironment,
    paymentStatus: paymentStatus ?? this.paymentStatus,
    productionStatus: productionStatus ?? this.productionStatus,
    deliveryStatus: deliveryStatus ?? this.deliveryStatus,
    slot: slot,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
    paymentUrl: paymentUrl,
    customerStatus: customerStatus,
  );

  Map<String, dynamic> toJson() => {
    'orderStatus': orderStatus.name,
    'serverTotal': serverTotal,
    'rawOrderStatus': rawOrderStatus,
    'rawPaymentStatus': rawPaymentStatus,
    'rawProductionStatus': rawProductionStatus,
    'rawDeliveryStatus': rawDeliveryStatus,
    'id': id,
    'userId': userId,
    'items': items.map((i) => i.toJson()).toList(),
    'address': address.toJson(),
    'subtotal': subtotal,
    'deliveryFee': deliveryFee,
    'serviceFee': serviceFee,
    'discount': discount,
    'coveredAmount': coveredAmount,
    'automatic': automatic,
    'paymentMethodLabel': paymentMethodLabel,
    'simulatedPayment': simulatedPayment,
    'paymentEnvironment': paymentEnvironment.name,
    'paymentStatus': paymentStatus.name,
    'productionStatus': productionStatus.name,
    'deliveryStatus': deliveryStatus.name,
    'slot': slot,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory CustomerOrder.fromJson(Map<String, dynamic> json) => CustomerOrder(
    orderStatus:
        OrderStatus.values
            .where((v) => v.name == json['orderStatus'])
            .firstOrNull ??
        OrderStatus.unknown,
    serverTotal: json['serverTotal'] as int?,
    rawOrderStatus: json['rawOrderStatus'] as String?,
    rawPaymentStatus: json['rawPaymentStatus'] as String?,
    rawProductionStatus: json['rawProductionStatus'] as String?,
    rawDeliveryStatus: json['rawDeliveryStatus'] as String?,
    id: json['id'] as String,
    userId: json['userId'] as String,
    items: (json['items'] as List)
        .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
        .toList(),
    address: Address.fromJson(json['address'] as Map<String, dynamic>),
    subtotal: (json['subtotal'] as num).toInt(),
    deliveryFee: (json['deliveryFee'] as num).toInt(),
    serviceFee: (json['serviceFee'] as num).toInt(),
    discount: (json['discount'] as num?)?.toInt() ?? 0,
    coveredAmount: (json['coveredAmount'] as num?)?.toInt() ?? 0,
    automatic: json['automatic'] as bool? ?? false,
    paymentMethodLabel: json['paymentMethodLabel'] as String,
    simulatedPayment: json['simulatedPayment'] as bool? ?? false,
    paymentEnvironment:
        PaymentEnvironment.values
            .where((value) => value.name == json['paymentEnvironment'])
            .firstOrNull ??
        PaymentEnvironment.unknown,
    paymentStatus: PaymentStatus.values.firstWhere(
      (e) => e.name == json['paymentStatus'],
      orElse: () => PaymentStatus.unknown,
    ),
    productionStatus: ProductionStatus.values.firstWhere(
      (e) => e.name == json['productionStatus'],
      orElse: () => ProductionStatus.unknown,
    ),
    deliveryStatus: DeliveryStatus.values.firstWhere(
      (e) => e.name == json['deliveryStatus'],
      orElse: () => DeliveryStatus.unknown,
    ),
    slot: json['slot'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
    paymentUrl: json['paymentUrl'] as String?,
  );
}

/// One customer-facing event of the order chronology (labelled by the Core API).
@immutable
class TrackingEvent {
  final String type;
  final String label;
  final DateTime at;
  const TrackingEvent({
    required this.type,
    required this.label,
    required this.at,
  });
}

@immutable
class TrackingSnapshot {
  final String orderId;
  final String deliveryStatus;
  final double? courierLatitude;
  final double? courierLongitude;
  final DateTime? recordedAt;

  /// Customer status computed by the Core API; null when the server did not send it.
  final String? customerStatus;

  /// Courier first name and vehicle type, only while a courier is assigned.
  final String? courierFirstName;
  final String? courierVehicleType;
  final List<TrackingEvent> timeline;

  /// The server logged a delay alert (acceptance, preparation or delivery).
  final bool late;

  /// Why the delivery failed (CUSTOMER_UNREACHABLE, ADDRESS_ISSUE, DAMAGED_ORDER,
  /// OTHER); null when the delivery did not fail or the server did not send it.
  final String? failureReason;

  /// Planned times from the Core API (kitchen time or estimate + zone delay):
  /// a forecast, sent only once the kitchen accepted an ASAP order.
  final DateTime? estimatedReadyAt;
  final DateTime? estimatedDeliveryAt;

  /// True when the kitchen gave no ready time and the server estimated it.
  final bool readyAtEstimated;

  /// Real hand-over time, recorded by the server at delivery.
  final DateTime? deliveredAt;

  const TrackingSnapshot({
    required this.orderId,
    required this.deliveryStatus,
    this.courierLatitude,
    this.courierLongitude,
    this.recordedAt,
    this.customerStatus,
    this.courierFirstName,
    this.courierVehicleType,
    this.timeline = const [],
    this.late = false,
    this.failureReason,
    this.estimatedReadyAt,
    this.estimatedDeliveryAt,
    this.readyAtEstimated = false,
    this.deliveredAt,
  });

  bool get hasCourierPosition =>
      courierLatitude != null && courierLongitude != null;
  bool get hasCourier => courierVehicleType != null;
}

enum TicketStatus { open, inProgress, resolved }

extension TicketStatusX on TicketStatus {
  String get label => switch (this) {
    TicketStatus.open => 'Ouvert',
    TicketStatus.inProgress => 'En cours',
    TicketStatus.resolved => 'Résolu',
  };
}

@immutable
class SupportMessage {
  final String id;
  final String body;
  final bool fromUser;
  final DateTime createdAt;

  const SupportMessage({
    required this.id,
    required this.body,
    required this.fromUser,
    required this.createdAt,
  });
}

/// Public contact details of the business, shown in the help centre.
@immutable
class BusinessContact {
  const BusinessContact({this.phone, this.email});
  final String? phone;
  final String? email;

  factory BusinessContact.fromJson(Map<String, dynamic> json) {
    String? text(Object? v) =>
        v is String && v.trim().isNotEmpty ? v.trim() : null;
    return BusinessContact(
      phone: text(json['phone']),
      email: text(json['email']),
    );
  }
}

@immutable
class SupportTicket {
  final String id;
  final String subject;
  final String? orderId;
  final TicketStatus status;
  final List<SupportMessage> messages;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SupportTicket({
    required this.id,
    required this.subject,
    required this.status,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
    this.orderId,
  });

  SupportTicket copyWith({
    TicketStatus? status,
    List<SupportMessage>? messages,
  }) => SupportTicket(
    id: id,
    subject: subject,
    orderId: orderId,
    status: status ?? this.status,
    messages: messages ?? this.messages,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
  );
}
