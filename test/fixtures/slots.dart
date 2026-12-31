import 'package:miadounou/core/models/availability.dart';
import 'package:miadounou/core/models/cart_models.dart';

/// Même panier chez « Cuisine B » : 400 F de plus en plats, 200 F en livraison.
Map<String, dynamic> alternativeJson({String? start}) => {
  'kitchenId': 'k2',
  'kitchenName': 'Cuisine B',
  'items': [
    {
      'id': 'line',
      'name': 'Attiéké',
      'quantity': 1,
      'lineTotal': 1400,
      'allergens': ['arachide'],
    },
  ],
  'subtotal': 1400,
  'deliveryFee': 700,
  'discount': 0,
  'total': 2100,
  'startsAt': start == null ? null : '2026-12-29T$start:00.000Z',
  'endsAt': null,
  'estimatedAt': '2026-12-29T12:55:00.000Z',
  'date': '2026-12-29',
  'startTime': start,
  'endTime': start == null ? null : '13:30',
  'estimatedTime': start ?? '12:55',
  'current': {'subtotal': 1000, 'deliveryFee': 500, 'total': 1500},
};

/// Mardi 29 décembre 2026 : trois plages à partir de 13:00 par défaut.
Map<String, dynamic> availabilityJson({
  String date = '2026-12-29',
  List<String> slots = const ['13:00', '13:30', '14:00'],
  Set<String> full = const {},
  String? nextDate,
  String? asapReason,
  Map<String, dynamic>? blocked,
  Map<String, dynamic>? alternative,
}) => {
  'serverNow': '2026-12-29T12:15:00.000Z',
  'today': '2026-12-29',
  'timezone': 'Africa/Abidjan',
  'date': date,
  'minDate': '2026-12-29',
  'maxDate': '2027-06-27',
  'travelEstimated': true,
  'kitchenId': 'k',
  'blocked': blocked,
  'asap': {
    'available': asapReason == null && blocked == null,
    'estimatedAt': '2026-12-29T12:50:00.000Z',
    'estimatedTime': asapReason == null && blocked == null ? '12:50' : null,
    'reason': asapReason,
  },
  'slots': [
    for (final start in slots)
      () {
        final startsAt = DateTime.parse('${date}T$start:00.000Z');
        final endsAt = startsAt.add(const Duration(minutes: 30));
        return {
          'id': startsAt.toIso8601String(),
          'startsAt': startsAt.toIso8601String(),
          'endsAt': endsAt.toIso8601String(),
          'startTime': start,
          'endTime': endsAt.toIso8601String().substring(11, 16),
          'state': full.contains(start) ? 'full' : 'available',
        };
      }(),
  ],
  'nextDate': nextDate,
  'alternative': alternative,
};

DeliveryAvailability slotAvailability({
  String date = '2026-12-29',
  List<String> slots = const ['13:00', '13:30', '14:00'],
  Set<String> full = const {},
  String? nextDate,
  String? asapReason,
  Map<String, dynamic>? blocked,
  Map<String, dynamic>? alternative,
}) => DeliveryAvailability.fromJson(
  availabilityJson(
    date: date,
    slots: slots,
    full: full,
    nextDate: nextDate,
    asapReason: asapReason,
    blocked: blocked,
    alternative: alternative,
  ),
);

DeliverySlot slotAt(DateTime startsAt) => DeliverySlot(
  startsAt: startsAt,
  date: startsAt.toIso8601String().substring(0, 10),
  startTime: startsAt.toIso8601String().substring(11, 16),
  endTime: startsAt
      .add(const Duration(minutes: 30))
      .toIso8601String()
      .substring(11, 16),
);

CartItem slotCartItem() => CartItem.fromJson({
  'id': 'line',
  'productId': 'p',
  'kitchenId': 'k',
  'productName': 'Attiéké',
  'imageAsset': '',
  'quantity': 1,
  'unitBasePrice': 1000,
  'modifiers': [],
  'removals': [],
  'allergens': [],
  'createdAt': '2026-12-29T12:00:00Z',
  'updatedAt': '2026-12-29T12:00:00Z',
});
