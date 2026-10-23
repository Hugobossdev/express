import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/order_models.dart';

/// Only opaque identifiers and retry keys. No credentials or order snapshot.
class PendingCheckout {
  const PendingCheckout({
    required this.quoteId,
    required this.orderKey,
    required this.paymentKey,
    required this.resolveKey,
    this.orderId,
  });

  final String quoteId;
  final String orderKey;
  final String paymentKey;
  final String resolveKey;
  final String? orderId;

  PendingCheckout withOrder(String id) => PendingCheckout(
    quoteId: quoteId,
    orderKey: orderKey,
    paymentKey: paymentKey,
    resolveKey: resolveKey,
    orderId: id,
  );

  Map<String, dynamic> toJson() => {
    'version': 1,
    'quoteId': quoteId,
    'orderKey': orderKey,
    'paymentKey': paymentKey,
    'resolveKey': resolveKey,
    if (orderId != null) 'orderId': orderId,
  };

  factory PendingCheckout.fromJson(dynamic json) {
    const fields = {
      'version',
      'quoteId',
      'orderKey',
      'paymentKey',
      'resolveKey',
      'orderId',
    };
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    if (json is! Map<String, dynamic> ||
        json['version'] != 1 ||
        json.keys.any((key) => !fields.contains(key)) ||
        ['quoteId', 'orderKey', 'paymentKey', 'resolveKey'].any(
          (key) => json[key] is! String || !uuid.hasMatch(json[key] as String),
        ) ||
        (json['orderId'] != null &&
            (json['orderId'] is! String ||
                !uuid.hasMatch(json['orderId'] as String)))) {
      throw StateError(
        'La reprise enregistrée est illisible. Consulte tes commandes avant de recommencer.',
      );
    }
    return PendingCheckout(
      quoteId: json['quoteId'] as String,
      orderKey: json['orderKey'] as String,
      paymentKey: json['paymentKey'] as String,
      resolveKey: json['resolveKey'] as String,
      orderId: json['orderId'] as String?,
    );
  }
}

abstract interface class CheckoutRecoveryRepository {
  Future<PendingCheckout?> pendingCheckout();
  Future<DemoOrder> recoverCheckout();
  Future<DemoOrder?> resolveCheckout();
  Future<void> acknowledgeCheckout(String orderId);
}

class CheckoutRecoveryStore {
  static Future<void> _tail = Future.value();
  static const _prefix = 'miadounou.checkout.v1.';

  String _environment(String environment) =>
      '$_prefix${base64Url.encode(utf8.encode(environment))}.';
  String _key(String environment, String owner) =>
      '${_environment(environment)}${base64Url.encode(utf8.encode(owner))}';

  // Shared queue across repository instances: logout purges after pending writes.
  Future<T> _serial<T>(Future<T> Function() action) {
    final result = _tail.then((_) => action());
    _tail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return result;
  }

  Future<PendingCheckout?> read(String environment, String owner) =>
      _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_key(environment, owner));
        return raw == null ? null : PendingCheckout.fromJson(jsonDecode(raw));
      });

  Future<void> reserve(
    String environment,
    String owner,
    PendingCheckout value, {
    required bool Function() isCurrent,
  }) => _write(environment, owner, value, isCurrent: isCurrent, create: true);

  Future<void> write(
    String environment,
    String owner,
    PendingCheckout value, {
    required bool Function() isCurrent,
  }) => _write(environment, owner, value, isCurrent: isCurrent, create: false);

  Future<void> _write(
    String environment,
    String owner,
    PendingCheckout value, {
    required bool Function() isCurrent,
    required bool create,
  }) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    if (!isCurrent()) throw StateError('La session a changé. Reconnecte-toi.');
    final previous = prefs.getString(_key(environment, owner));
    if (create
        ? previous != null
        : previous == null ||
              PendingCheckout.fromJson(jsonDecode(previous)).orderKey !=
                  value.orderKey) {
      throw StateError('Une reprise doit être vérifiée avant de continuer.');
    }
    PendingCheckout.fromJson(value.toJson());
    if (!await prefs.setString(
      _key(environment, owner),
      jsonEncode(value.toJson()),
    )) {
      throw StateError(
        'Impossible de mémoriser la reprise. Aucune nouvelle étape ne sera lancée.',
      );
    }
  });

  Future<void> remove(
    String environment,
    String owner, {
    required bool Function() isCurrent,
    required String expectedKey,
  }) => _serial(() async {
    final prefs = await SharedPreferences.getInstance();
    if (!isCurrent()) throw StateError('La session a changé.');
    final raw = prefs.getString(_key(environment, owner));
    if (raw == null) return;
    if (PendingCheckout.fromJson(jsonDecode(raw)).orderKey != expectedKey)
      throw StateError('La reprise a changé.');
    if (!await prefs.remove(_key(environment, owner)))
      throw StateError('Impossible d’effacer la reprise.');
  });

  Future<void> clearOwner(String environment, String owner) =>
      _serial(() async {
        final prefs = await SharedPreferences.getInstance();
        final key = _key(environment, owner);
        if (prefs.containsKey(key) && !await prefs.remove(key)) {
          throw StateError('Impossible d’effacer la reprise locale.');
        }
      });
}
