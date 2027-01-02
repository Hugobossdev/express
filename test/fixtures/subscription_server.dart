import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/payment_models.dart';

import 'group_server.dart';
import 'mock_repositories.dart';

Map<String, dynamic> termsJson({
  String name = 'Semaine active',
  int price = 15000,
  int days = 7,
  int meals = 5,
  int cap = 4000,
  bool deliveryIncluded = true,
  List<int> deliveryDays = const [1, 2, 3, 4, 5],
  List<String> zones = const ['Cocody', 'Plateau'],
}) => {
  'name': name,
  'description': 'Cinq déjeuners pour la semaine.',
  'price': price,
  'currency': 'XOF',
  'days': days,
  'meals': meals,
  'cap': cap,
  'categories': [
    {'id': 'c1', 'name': 'Plats du jour'},
    {'id': 'c2', 'name': 'Grillades'},
  ],
  'deliveryIncluded': deliveryIncluded,
  'deliveryDays': deliveryDays,
  'zones': [
    for (final zone in zones) {'id': zone, 'name': zone},
  ],
};

Map<String, dynamic> planJson(
  String id, {
  int version = 2,
  Map<String, dynamic>? terms,
}) => {...terms ?? termsJson(), 'id': id, 'code': id, 'version': version};

Map<String, dynamic> periodJson(
  String id, {
  String plan = 'plan-1',
  String status = 'PAID',
  String? startsAt = '2027-01-05T10:00:00.000Z',
  String? endsAt = '2027-01-13T00:00:00.000Z',
  Map<String, dynamic>? terms,
  Map<String, dynamic> more = const {},
}) => {
  'id': id,
  'planId': plan,
  'terms': terms ?? termsJson(),
  'price': (terms ?? termsJson())['price'],
  'status': status,
  'paidAt': status == 'PAID' ? startsAt : null,
  'startsAt': startsAt,
  'endsAt': endsAt,
  ...more,
};

const _noPause = {'pausedAt': null, 'resumedAt': null, 'pauseEndsAt': null};

/// Une demande à payer, avant ou pendant un abonnement.
Map<String, dynamic> requestJson(String id) => periodJson(
  id,
  status: 'PENDING_PAYMENT',
  startsAt: null,
  endsAt: null,
  more: {
    'paymentExpiresAt': DateTime.now()
        .add(const Duration(minutes: 15))
        .toUtc()
        .toIso8601String(),
  },
);

/// Un abonnement, comme `GET /subscriptions` l'écrit.
Map<String, dynamic> subscriptionJson({
  String status = 'ACTIVE',
  bool current = true,
  bool cancelAtEnd = false,
  Map<String, dynamic> pauseDates = _noPause,
  Map<String, dynamic>? request,
  Map<String, dynamic>? next,
  Map<String, dynamic>? last,
  int available = 3,
  int carried = 0,
  int reserved = 1,
  int consumed = 1,
  int returned = 0,
  List<Map<String, dynamic>> grace = const [],
  ({bool allowed, String? reason, int carried}) renewal = (
    allowed: false,
    reason: 'Le renouvellement ouvre 3 jours avant la fin.',
    carried: 3,
  ),
  ({bool allowed, String? reason}) pause = (allowed: true, reason: null),
  List<Map<String, dynamic>> uses = const [],
}) => {
  'id': 'sub-1',
  'status': status,
  'cancelAtEnd': cancelAtEnd,
  'createdAt': '2027-01-05T10:00:00.000Z',
  'current': current ? periodJson('p1', more: pauseDates) : null,
  'next': next,
  'request': request,
  'last': last ?? (current ? periodJson('p1') : null),
  'meals': {
    'available': available,
    'carried': carried,
    'reserved': reserved,
    'consumed': consumed,
    'returned': returned,
  },
  'grace': grace,
  'renewal': {
    'allowed': renewal.allowed,
    'reason': renewal.reason,
    'carried': renewal.carried,
  },
  'pause': {'allowed': pause.allowed, 'reason': pause.reason, 'days': 14},
  'uses': uses,
};

/// La première demande d'un client : rien de payé, aucun repas.
Map<String, dynamic> pendingJson() => subscriptionJson(
  status: 'PENDING_PAYMENT',
  current: false,
  request: requestJson('p1'),
  available: 0,
  reserved: 0,
  consumed: 0,
  renewal: (allowed: false, reason: 'Une demande est ouverte.', carried: 0),
  pause: (allowed: false, reason: 'Aucun abonnement en cours.'),
);

Map<String, dynamic> attemptJson(
  String id, {
  String channel = 'orange-money-ci',
  String status = 'PROCESSING',
  Map<String, dynamic>? nextAction,
  String? failure,
}) => {
  'id': id,
  'amount': 15000,
  'channel': channel,
  'status': status,
  'nextAction': ?nextAction,
  'failureMessage': ?failure,
  'payerPhoneLast4': '8646',
};

/// L'abonnement vu par Express : formules publiées, abonnement et paiement.
class SubscriptionRoutes {
  bool enabled = false;
  List<Map<String, dynamic>> plans = [];
  Map<String, dynamic>? subscription;

  /// La dernière tentative, telle que la relecture du paiement la renvoie.
  Map<String, dynamic>? attempt;

  http.Response call(http.Request r) {
    final path = r.url.path.replaceFirst('/api/v1/subscriptions', '');
    if (path == '/plans') return reply(plans);
    if (r.method == 'GET') {
      return reply({
        'enabled': enabled,
        'items': [?subscription],
        'nextCursor': null,
        'rules': {
          'pauseDays': 14,
          'renewalDays': 3,
          'returnedMealDays': 7,
          'latePaymentHours': 24,
        },
      });
    }
    if (path.endsWith('/pay')) return reply(attempt, 201);
    if (path.endsWith('/payment/refresh')) {
      return reply({
        'periodId': 'p1',
        'periodStatus': subscription?['request'] == null
            ? 'PAID'
            : 'PENDING_PAYMENT',
        'attempt': ?attempt,
        'subscription': subscription,
      });
    }
    return reply(subscription ??= pendingJson());
  }
}

/// Les moyens de paiement du serveur, sans commande.
class PayingOrders extends MockOrderRepository {
  final simulated = <String>[];
  @override
  Future<PaymentOptions> fetchPaymentOptions() async => const PaymentOptions(
    provider: 'saspay',
    mode: PaymentMode.redirect,
    environment: PaymentEnvironment.live,
    cashOnDelivery: true,
    minimumAmount: 200,
    channels: [
      PaymentChannel(
        id: 'orange-money-ci',
        label: 'Orange Money',
        flow: PaymentFlow.otp,
        requiresPhone: true,
        ussd: '#144*82#',
      ),
      PaymentChannel(
        id: 'mtn-ci',
        label: 'MTN MoMo',
        flow: PaymentFlow.push,
        requiresPhone: true,
      ),
    ],
  );
  @override
  Future<void> simulatePayment(String intentId, String outcome) async =>
      simulated.add('$intentId $outcome');
}
