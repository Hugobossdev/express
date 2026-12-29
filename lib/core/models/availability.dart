import '../repositories/api_values.dart';
import '../repositories/http_api_client.dart';
import '../validation/user_error_message.dart';

/// A delivery window. Its hours are written by the server in the kitchen's
/// timezone: the phone may be set to another one.
class DeliverySlot {
  const DeliverySlot({
    required this.startsAt,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.full = false,
  });

  /// Sent to the server; never shown.
  final DateTime startsAt;

  /// `YYYY-MM-DD`, day of the kitchen.
  final String date;
  final String startTime, endTime;
  final bool full;

  String get label => '$startTime – $endTime';
}

/// Another kitchen able to serve the whole basket at the time asked. Never
/// applied without the customer's agreement: its dishes and fees cost otherwise.
class KitchenAlternative {
  const KitchenAlternative({
    required this.kitchenId,
    required this.kitchenName,
    required this.items,
    required this.allergens,
    required this.subtotal,
    required this.deliveryFee,
    required this.discount,
    required this.total,
    required this.date,
    required this.estimatedTime,
    this.slot,
    this.currentSubtotal,
    this.currentDeliveryFee,
  });

  final String kitchenId, kitchenName;
  final List<({String name, int quantity, int lineTotal})> items;
  final Set<String> allergens;
  final int subtotal, deliveryFee, discount, total;

  /// The window asked, or null for as soon as possible.
  final DeliverySlot? slot;
  final String date, estimatedTime;

  /// Same basket in the address's kitchen; null when it has no price there.
  final int? currentSubtotal, currentDeliveryFee;

  factory KitchenAlternative.fromJson(Map<String, dynamic> json) {
    int amount(Object? value) => ApiValues.integer(value, 'autre cuisine');
    String text(Object? value) => ApiValues.text(value, 'autre cuisine');
    final date = text(json['date']);
    final current = json['current'] == null
        ? null
        : ApiValues.map(json['current'], 'cuisine actuelle');
    return KitchenAlternative(
      kitchenId: text(json['kitchenId']),
      kitchenName: text(json['kitchenName']),
      items: [
        for (final raw in ApiValues.list(json['items'], 'autre cuisine'))
          () {
            final line = ApiValues.map(raw, 'autre cuisine');
            return (
              name: text(line['name']),
              quantity: amount(line['quantity']),
              lineTotal: amount(line['lineTotal']),
            );
          }(),
      ],
      allergens: {
        for (final raw in ApiValues.list(json['items'], 'autre cuisine'))
          for (final name in ApiValues.list(
            ApiValues.map(raw, 'autre cuisine')['allergens'],
            'allergènes',
          ))
            text(name),
      },
      subtotal: amount(json['subtotal']),
      deliveryFee: amount(json['deliveryFee']),
      discount: amount(json['discount']),
      total: amount(json['total']),
      date: date,
      estimatedTime: text(json['estimatedTime']),
      slot: json['startsAt'] == null
          ? null
          : DeliverySlot(
              startsAt: ApiValues.date(json['startsAt'], 'autre cuisine'),
              date: date,
              startTime: text(json['startTime']),
              endTime: text(json['endTime']),
            ),
      currentSubtotal: current == null ? null : amount(current['subtotal']),
      currentDeliveryFee: current == null
          ? null
          : amount(current['deliveryFee']),
    );
  }
}

/// What the kitchen can promise for this basket, address and day.
class DeliveryAvailability {
  const DeliveryAvailability({
    required this.today,
    required this.date,
    required this.minDate,
    required this.maxDate,
    required this.slots,
    this.nextDate,
    this.asapTime,
    this.asapReason,
    this.blockedMessage,
    this.alternative,
  });

  final String today, date, minDate, maxDate;
  final List<DeliverySlot> slots;

  /// Next day with a free window, when [date] has none.
  final String? nextDate;

  /// Estimated arrival when ordering now; null when it is not possible.
  final String? asapTime;
  final String? asapReason;

  /// The basket cannot be served at any time: what to tell the customer.
  final String? blockedMessage;

  final KitchenAlternative? alternative;

  bool get asapAvailable => asapTime != null;
  bool get hasRoom => slots.any((slot) => !slot.full);

  factory DeliveryAvailability.fromJson(Map<String, dynamic> json) {
    final date = ApiValues.text(json['date'], 'jour de livraison');
    final asap = ApiValues.map(json['asap'], 'livraison immédiate');
    final blocked = json['blocked'] == null
        ? null
        : ApiValues.map(json['blocked'], 'refus de créneau');
    return DeliveryAvailability(
      today: ApiValues.text(json['today'], 'jour de la cuisine'),
      date: date,
      minDate: ApiValues.text(json['minDate'], 'premier jour'),
      maxDate: ApiValues.text(json['maxDate'], 'dernier jour'),
      nextDate: json['nextDate'] as String?,
      alternative: json['alternative'] == null
          ? null
          : KitchenAlternative.fromJson(
              ApiValues.map(json['alternative'], 'autre cuisine'),
            ),
      asapTime: ApiValues.boolean(asap['available'], 'livraison immédiate')
          ? ApiValues.text(asap['estimatedTime'], 'heure estimée')
          : null,
      asapReason: asap['reason'] as String?,
      blockedMessage: blocked == null
          ? null
          : apiErrorMessage(
              ApiException(
                '${blocked['message']}',
                statusCode: 409,
                code: blocked['code'] as String?,
              ),
            ),
      slots: [
        for (final raw in ApiValues.list(json['slots'], 'créneaux'))
          () {
            final slot = ApiValues.map(raw, 'créneau');
            return DeliverySlot(
              startsAt: ApiValues.date(slot['startsAt'], 'début du créneau'),
              date: date,
              startTime: ApiValues.text(slot['startTime'], 'début du créneau'),
              endTime: ApiValues.text(slot['endTime'], 'fin du créneau'),
              full: slot['state'] != 'available',
            );
          }(),
      ],
    );
  }

  static const _days = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  static const _months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  /// "Aujourd’hui, mardi 29 décembre", relative to the kitchen's own day.
  String dayLabel(String day) {
    final at = DateTime.parse('${day}T00:00:00Z');
    final name =
        '${_days[at.weekday - 1]} ${at.day == 1 ? '1er' : at.day} ${_months[at.month - 1]}';
    return switch (at.difference(DateTime.parse('${today}T00:00:00Z')).inDays) {
      0 => 'Aujourd’hui, $name',
      1 => 'Demain, $name',
      _ => name[0].toUpperCase() + name.substring(1),
    };
  }
}
