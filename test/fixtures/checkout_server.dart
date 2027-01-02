import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'api_fixtures.dart';
import 'group_bench.dart';
import 'group_server.dart';
import 'meal_server.dart';
import 'slots.dart';

/// Devis et commandes comme le serveur les calcule : un repas couvre un plat à 3 500 F
/// jusqu'à [cap], et la livraison dès qu'un repas est employé.
class CheckoutRoutes {
  CheckoutRoutes(this.bench) {
    final ordinary = bench.server.answer;
    bench.server.answer = (r) => _route(r) ?? ordinary(r);
    bench
      ..pricing = HttpPricingRepository(bench.server.api)
      ..orders = HttpOrderRepository(bench.server.api);
  }
  final GroupBench bench;

  /// Repas disponibles ; nul : ce client n'a pas d'abonnement.
  int? available = 3;
  int cap = 4000, quantity = 2;
  bool cash = true;
  String? refusal;

  /// Version de la semaine que le devis a lue.
  int weekVersion = 0;
  Map<String, dynamic>? quoted;
  Map<String, dynamic> order = {};

  List<Map<String, dynamic>> get quotes => _bodies('quote');
  List<Map<String, dynamic>> get orders => _bodies('/orders');
  List<Map<String, dynamic>> _bodies(String path) => [
    for (final r in bench.server.writes)
      if (r.url.path.endsWith(path) || r.url.path.endsWith('${path}s'))
        jsonDecode(r.body) as Map<String, dynamic>,
  ];

  http.Response? _route(http.Request r) {
    final path = r.url.path.replaceFirst('/api/v1', '');
    if (path == '/checkout/quotes' || path.endsWith('/quote')) {
      return _quote(jsonDecode(r.body) as Map<String, dynamic>, path);
    }
    if (path == '/checkout/availability') return reply(availabilityJson());
    if (path == '/checkout/payment-options') {
      return reply({
        'provider': 'saspay',
        'mode': 'redirect',
        'environment': 'live',
        'minimumAmount': 200,
        'cashOnDelivery': cash,
        'channels': [
          {
            'id': 'card',
            'label': 'Carte bancaire',
            'flow': 'redirect',
            'requiresPhone': false,
          },
        ],
      });
    }
    if (path == '/orders' && r.method == 'GET') {
      return reply({'items': <Object>[]});
    }
    if (path.startsWith('/orders')) return _order();
    return null;
  }

  http.Response _quote(Map<String, dynamic> body, String path) {
    final asked = body['includedMeals'], coupon = body['couponCode'];
    final max = coupon != null || available == null || refusal != null
        ? 0
        : quantity.clamp(0, available!);
    if (asked is int && asked > max) {
      return reply(
        'Tu peux utiliser $max repas inclus au plus sur ce panier.',
        409,
        'INCLUDED_MEALS_UNAVAILABLE',
      );
    }
    final used = asked is int ? asked : max;
    final reason =
        refusal ??
        (coupon != null
            ? 'Un code promo ne se cumule pas avec les repas inclus. Choisis l’un ou l’autre.'
            : null);
    final subtotal = 3500 * quantity, covered = used * cap.clamp(0, 3500);
    final fee = used > 0 ? 0 : 1000, discount = coupon == null ? 0 : 500;
    final monday = RegExp(r'/schedules/([^/]+)/weeks/([^/]+)/quote')
        .firstMatch(path);
    quoted = {
      'id': 'quote-${quotes.length}',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'expiresAt': DateTime.now()
          .add(const Duration(minutes: 10))
          .toUtc()
          .toIso8601String(),
      'snapshot': {
        if (monday != null)
          'meal': {
            'scheduleId': monday[1],
            'monday': monday[2],
            'version': 3,
            'weekVersion': weekVersion,
          },
        'items': [
          {
            ...mealLineJson(quantity: quantity),
            'id': 'line-meal',
            'createdAt': '2027-01-04T10:00:00.000Z',
            'updatedAt': '2027-01-04T10:00:00.000Z',
          },
        ],
      },
      'subtotal': subtotal,
      'deliveryFee': fee,
      'serviceFee': 0,
      'discount': discount,
      'coveredAmount': covered,
      'total': subtotal + fee - discount - covered,
      'includedMeals': available == null
          ? null
          : {
              'available': refusal == null ? available : 0,
              'max': reason == null ? max : 0,
              'reason': reason == null
                  ? null
                  : {'code': 'REASON', 'message': reason},
              'endsAt': null,
              'deliveryIncluded': true,
              'used': reason == null ? used : 0,
              'amount': reason == null ? covered : 0,
              'periodId': 'p1',
            },
    };
    return reply(quoted);
  }

  http.Response _order() {
    final free = quoted?['total'] == 0;
    return http.Response(
      encodeApiFixture({
        'data': {
          'id': 'order-1',
          'status': 'CONFIRMED',
          'paymentMethod': free ? 'free' : 'cash',
          'paymentStatus': free ? 'SUCCEEDED' : 'PENDING',
          for (final key in [
            'subtotal',
            'deliveryFee',
            'discount',
            'coveredAmount',
            'total',
          ])
            key: quoted?[key] ?? 0,
          'serviceFee': 0,
          ...order,
        },
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

/// Un accord relu, comme `GET /schedules/:id/automation` l'écrit.
Map<String, dynamic> automationJson({
  String state = 'OFF',
  bool enabled = true,
  String? reason,
  String? stopped,
  int version = 3,
}) => {
  'scheduleId': 's1',
  'version': version,
  'enabled': enabled,
  'state': state,
  'stopped': stopped,
  'consentAt': state == 'ON' ? '2027-01-04T10:00:00.000Z' : null,
  'reason': reason == null ? null : {'code': 'REASON', 'message': reason},
  'dayOfWeek': 3,
  'time': '12:00',
  'timezone': 'Africa/Abidjan',
  'endsOn': null,
  'address': {'id': 'a1', 'label': 'Bureau'},
  'firstAt': reason == null ? '2027-01-06T12:00:00.000Z' : null,
  'hoursBefore': 24,
  'items': reason == null
      ? [
          {'name': 'Garba royal', 'details': 'Arachide', 'quantity': 2},
        ]
      : <Object>[],
  'mealsPerOrder': reason == null ? 2 : null,
  'maxTotal': 0,
  'formula': reason == null
      ? {'name': 'Semaine active', 'endsAt': '2027-01-13T00:00:00.000Z'}
      : null,
};
