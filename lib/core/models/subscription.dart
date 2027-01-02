/// Les conditions d'une formule, figées par le serveur au paiement.
class PlanTerms {
  PlanTerms.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      description = json['description'] as String,
      price = json['price'] as int,
      days = json['days'] as int,
      meals = json['meals'] as int,
      cap = json['cap'] as int,
      deliveryIncluded = json['deliveryIncluded'] as bool,
      deliveryDays = (json['deliveryDays'] as List).cast<int>(),
      categories = _names(json['categories']),
      zones = _names(json['zones']);
  final String name, description;
  final int price, days, meals, cap;
  final bool deliveryIncluded;

  /// Lundi = 1.
  final List<int> deliveryDays;

  /// [zones] vide : toutes.
  final List<String> categories, zones;

  static List<String> _names(Object? rows) => [
    for (final row in rows as List) (row as Map)['name'] as String,
  ];
}

class MealPlan {
  MealPlan.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      version = json['version'] as int,
      terms = PlanTerms.fromJson(json);
  final String id;
  final int version;
  final PlanTerms terms;
}

class SubscriptionPeriod {
  SubscriptionPeriod.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      planId = json['planId'] as String,
      terms = PlanTerms.fromJson(_map(json['terms'])),
      price = json['price'] as int,
      startsAt = _date(json['startsAt']),
      endsAt = _date(json['endsAt']),
      pauseEndsAt = _date(json['pauseEndsAt']),
      paymentExpiresAt = _date(json['paymentExpiresAt']);
  final String id, planId;
  final PlanTerms terms;
  final int price;
  final DateTime? startsAt, endsAt, pauseEndsAt, paymentExpiresAt;

  /// La fin tombe à minuit : le dernier jour utile est la veille.
  DateTime? get lastDay => endsAt?.subtract(const Duration(milliseconds: 1));
}

class MealUse {
  MealUse.fromJson(Map<String, dynamic> json)
    : orderId = json['orderId'] as String,
      quantity = json['quantity'] as int,
      amount = json['amount'] as int,
      returned = json['returnedAt'] != null,
      day = (_date(json['deliveryAt']) ?? _date(json['createdAt']))!;
  final String orderId;
  final int quantity, amount;
  final bool returned;
  final DateTime day;
}

class Subscription {
  Subscription.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      status = json['status'] as String,
      canceled = json['cancelAtEnd'] as bool,
      current = _period(json['current']),
      next = _period(json['next']),
      request = _period(json['request']),
      last = _period(json['last']),
      available = _map(json['meals'])['available'] as int,
      carried = _map(json['meals'])['carried'] as int,
      reserved = _map(json['meals'])['reserved'] as int,
      consumed = _map(json['meals'])['consumed'] as int,
      returned = _map(json['meals'])['returned'] as int,
      grace = [
        for (final row in json['grace'] as List)
          (meals: row['meals'] as int, until: _date(row['until'])!),
      ],
      renewable = _map(json['renewal'])['allowed'] as bool,
      renewalReason = _map(json['renewal'])['reason'] as String?,
      renewalCarried = _map(json['renewal'])['carried'] as int,
      pausable = _map(json['pause'])['allowed'] as bool,
      uses = [
        for (final row in json['uses'] as List) MealUse.fromJson(_map(row)),
      ];
  final String id, status;

  /// Résilié : rien ne se renouvelle, les repas restent jusqu'à la fin.
  final bool canceled;
  final SubscriptionPeriod? current, next, request, last;
  final int available, carried, reserved, consumed, returned, renewalCarried;
  final List<({int meals, DateTime until})> grace;
  final bool renewable, pausable;
  final String? renewalReason;
  final List<MealUse> uses;

  bool get paused => status == 'PAUSED';

  /// Finie depuis peu : les repas attendent un renouvellement.
  bool get ended => status == 'ENDED';
  bool get running => status == 'ACTIVE' || paused;

  /// En cours, à payer ou à renouveler. Sinon, le client choisit une formule.
  bool get live => running || ended || status == 'PENDING_PAYMENT';

  /// Repas payés encore à employer, repas rendus compris.
  int get remaining => grace.fold(available, (sum, row) => sum + row.meals);

  bool paid(String periodId) =>
      [current, next, last].any((period) => period?.id == periodId);
}

/// Les délais que le serveur applique, pour les expliquer avant l'accord.
class SubscriptionRules {
  SubscriptionRules.fromJson(Map<String, dynamic> json)
    : pauseDays = json['pauseDays'] as int,
      renewalDays = json['renewalDays'] as int,
      returnedMealDays = json['returnedMealDays'] as int,
      latePaymentHours = json['latePaymentHours'] as int;
  final int pauseDays, renewalDays, returnedMealDays, latePaymentHours;
}

SubscriptionPeriod? _period(Object? row) =>
    row == null ? null : SubscriptionPeriod.fromJson(_map(row));
DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);
Map<String, dynamic> _map(Object? row) => Map<String, dynamic>.from(row as Map);
