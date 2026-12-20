import 'package:flutter/foundation.dart';

@immutable
class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, dynamic> data;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.readAt,
    this.data = const {},
  });

  bool get isRead => readAt != null;
}

@immutable
class LoyaltyReward {
  final String code;
  final String label;
  final int points;
  final bool available;
  final bool checkoutRedemptionAvailable;

  const LoyaltyReward({
    required this.code,
    required this.label,
    required this.points,
    required this.available,
    required this.checkoutRedemptionAvailable,
  });
}

@immutable
class LoyaltyAccount {
  final int points;
  final List<LoyaltyReward> rewards;

  const LoyaltyAccount({required this.points, required this.rewards});
}

@immutable
class LoyaltyEntry {
  final String id;
  final int points;
  final String reason;
  final DateTime createdAt;

  const LoyaltyEntry({
    required this.id,
    required this.points,
    required this.reason,
    required this.createdAt,
  });
}
