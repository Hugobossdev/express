import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/payment_models.dart';
import '../models/subscription.dart';
import '../repositories/compositions_repository.dart';
import '../repositories/subscriptions_repository.dart';
import '../validation/user_error_message.dart';

/// L'abonnement du client et les formules publiées. Le serveur compte les repas et décide de tout.
class SubscriptionController extends ChangeNotifier {
  SubscriptionController(this.repository) {
    unawaited(refresh());
  }
  final SubscriptionsRepository repository;

  /// Gardés à l'écran si la lecture suivante échoue. [rules] nul : jamais lus.
  Subscription? subscription;
  SubscriptionRules? rules;
  List<MealPlan> plans = const [];
  bool enabled = false, loading = false, busy = false;
  String? error;
  bool _offline = false, _disposed = false;
  int _reads = 0;

  bool get ready => rules != null;

  /// Option fermée et rien de payé : rien à montrer. Jamais lue faute de réseau : l'écran le dit.
  bool get visible =>
      enabled || subscription?.live == true || (!ready && _offline);

  /// Une nouvelle formule se choisit sans abonnement en cours, ou pour le renouveler.
  bool get canChoose =>
      enabled && (subscription?.live != true || subscription!.renewable);
  bool get renewing => subscription?.live == true && subscription!.renewable;

  MealPlan? plan(String id) => plans.where((plan) => plan.id == id).firstOrNull;

  Future<void> refresh() async {
    if (_disposed || !repository.signedIn) return;
    final read = ++_reads;
    loading = true;
    notifyListeners();
    try {
      final next = await repository.read();
      final published = next.enabled
          ? await repository.plans()
          : const <MealPlan>[];
      if (_disposed || read != _reads) return;
      enabled = next.enabled;
      subscription = next.subscription;
      plans = published;
      rules = next.rules;
      error = null;
    } catch (failure) {
      if (_disposed || read != _reads) return;
      error = userErrorMessage(failure);
      _offline = unconfirmed(failure);
    }
    loading = false;
    notifyListeners();
  }

  /// Une écriture à la fois. Refusée ou sans réponse, l'état est relu avant de le dire.
  Future<void> _write(Future<Subscription> Function() send) async {
    if (busy) throw StateError('Une modification est déjà en cours.');
    busy = true;
    notifyListeners();
    try {
      _show(await send());
    } catch (_) {
      await refresh();
      rethrow;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _show(Subscription next) {
    if (_disposed) return;
    // Une lecture partie avant ne remplace pas cet état.
    _reads++;
    loading = false;
    subscription = next;
    notifyListeners();
  }

  Future<void> choose(MealPlan plan) => _write(
    () =>
        repository.request(plan, renewing: renewing ? subscription!.id : null),
  );
  Future<void> pause() => _write(() => repository.pause(subscription!.id));
  Future<void> resume() => _write(() => repository.resume(subscription!.id));
  Future<void> cancel(SubscriptionPeriod period) =>
      _write(() => repository.cancel(subscription!.id, period.id));

  Future<PaymentAttempt> pay(
    SubscriptionPeriod period, {
    required String channel,
    String? phone,
    String? otp,
  }) => repository.pay(
    subscription!.id,
    period.id,
    channel: channel,
    phone: phone,
    otp: otp,
  );
  Future<PaymentCheck> checkPayment(String id) async {
    final check = await repository.checkPayment(id);
    _show(check.subscription);
    return check;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
