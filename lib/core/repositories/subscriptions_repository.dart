import '../models/payment_models.dart';
import '../models/subscription.dart';
import 'compositions_repository.dart';
import 'http_api_client.dart';
import 'http_repositories.dart';

typedef SubscriptionRead = ({
  bool enabled,
  Subscription? subscription,
  SubscriptionRules rules,
});
typedef PaymentCheck = ({
  /// État de la période : PENDING_PAYMENT, PAID, EXPIRED, CANCELED ou REFUNDED.
  String status,
  PaymentAttempt? attempt,
  Subscription subscription,
});

class SubscriptionsRepository {
  SubscriptionsRepository(this._api) : _writes = RetriedWrites(_api);
  final HttpApiClient _api;
  final RetriedWrites _writes;

  bool get signedIn => _api.accessToken != null;

  Future<SubscriptionRead> read() async {
    final data = _map(await _api.get('/subscriptions', authenticated: true));
    final items = data['items'] as List;
    return (
      enabled: data['enabled'] as bool,
      subscription: items.isEmpty ? null : _view(items.first),
      rules: SubscriptionRules.fromJson(_map(data['rules'])),
    );
  }

  Future<List<MealPlan>> plans() async => [
    for (final row in await _api.get('/subscriptions/plans') as List)
      MealPlan.fromJson(_map(row)),
  ];

  /// [renewing] : l'abonnement dont les repas sont reportés ; sinon, un nouveau.
  Future<Subscription> request(MealPlan plan, {String? renewing}) => _write(
    renewing == null ? '/subscriptions' : '/subscriptions/$renewing/renew',
    {'planId': plan.id, 'version': plan.version},
  );
  Future<Subscription> pause(String id) => _write('/subscriptions/$id/pause');
  Future<Subscription> resume(String id) => _write('/subscriptions/$id/resume');
  Future<Subscription> cancel(String id, String periodId) =>
      _write('/subscriptions/$id/cancel', {'periodId': periodId});

  ({String request, String key})? _payment;

  /// Une réponse perdue rejoue la même tentative. Le code n'entre pas dans sa trace : il ne reste nulle part.
  Future<PaymentAttempt> pay(
    String id,
    String periodId, {
    required String channel,
    String? phone,
    String? otp,
  }) async {
    final request = '$periodId $channel $phone';
    final pending = _payment?.request == request
        ? _payment!
        : (request: request, key: HttpApiClient.newIdempotencyKey());
    _payment = pending;
    try {
      final attempt = HttpOrderRepository.attemptFromJson(
        _map(
          await _api.post(
            '/subscriptions/$id/pay',
            authenticated: true,
            idempotencyKey: pending.key,
            body: {
              'channel': channel,
              if (phone != null || otp != null)
                'payer': {'phone': ?phone, 'otp': ?otp},
            },
          ),
        ),
      );
      if (attempt == null) {
        throw const ApiException(
          'Réponse de paiement invalide. Vérifie le paiement avant de réessayer.',
        );
      }
      _payment = null;
      return attempt;
    } catch (error) {
      if (!unconfirmed(error)) _payment = null;
      rethrow;
    }
  }

  /// Relit la dernière tentative chez l'opérateur ; n'en lance jamais.
  Future<PaymentCheck> checkPayment(String id) async {
    final data = _map(
      await _api.post(
        '/subscriptions/$id/payment/refresh',
        authenticated: true,
        idempotencyKey: HttpApiClient.newIdempotencyKey(),
        body: const {},
      ),
    );
    return (
      status: data['periodStatus'] as String,
      attempt: data['attempt'] == null
          ? null
          : HttpOrderRepository.attemptFromJson(_map(data['attempt'])),
      subscription: _view(data['subscription']),
    );
  }

  Future<Subscription> _write(
    String path, [
    Map<String, dynamic>? body,
  ]) async => _view(await _writes.send('POST', path, body ?? const {}));

  Subscription _view(Object? row) => Subscription.fromJson(_map(row));
  Map<String, dynamic> _map(Object? row) =>
      Map<String, dynamic>.from(row as Map);
}
