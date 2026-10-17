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

@immutable
class GroupParticipant {
  final String userId;
  final String name;
  final DateTime joinedAt;

  const GroupParticipant({
    required this.userId,
    required this.name,
    required this.joinedAt,
  });
}

@immutable
class GroupOrderSession {
  final String id;
  final String name;
  final String code;
  final String status;
  final DateTime expiresAt;
  final List<GroupParticipant> participants;
  final bool sharedCheckoutAvailable;

  const GroupOrderSession({
    required this.id,
    required this.name,
    required this.code,
    required this.status,
    required this.expiresAt,
    required this.participants,
    required this.sharedCheckoutAvailable,
  });

  bool get isOpen => status == 'OPEN' && expiresAt.isAfter(DateTime.now());
}

@immutable
class ScheduledMealItem {
  final String productId;
  final int quantity;

  const ScheduledMealItem({required this.productId, required this.quantity});
}

@immutable
class MealSchedule {
  final String id;
  final String name;
  final int dayOfWeek;
  final String time;
  final String timezone;
  final bool enabled;
  final List<ScheduledMealItem> items;
  final bool automaticOrderingAvailable;

  const MealSchedule({
    required this.id,
    required this.name,
    required this.dayOfWeek,
    required this.time,
    required this.timezone,
    required this.enabled,
    required this.items,
    required this.automaticOrderingAvailable,
  });

  String get dayLabel => const [
        '',
        'Lundi',
        'Mardi',
        'Mercredi',
        'Jeudi',
        'Vendredi',
        'Samedi',
        'Dimanche',
      ][dayOfWeek.clamp(1, 7).toInt()];
}

@immutable
class SubscriptionPlan {
  final String code;
  final String name;
  final int price;
  final int mealsPerWeek;
  final String currency;
  final String billingPeriod;
  final bool paymentIntegrationAvailable;

  const SubscriptionPlan({
    required this.code,
    required this.name,
    required this.price,
    required this.mealsPerWeek,
    required this.currency,
    required this.billingPeriod,
    required this.paymentIntegrationAvailable,
  });
}

@immutable
class MealSubscription {
  final String id;
  final String plan;
  final String status;
  final int price;
  final int mealsPerWeek;
  final DateTime createdAt;

  const MealSubscription({
    required this.id,
    required this.plan,
    required this.status,
    required this.price,
    required this.mealsPerWeek,
    required this.createdAt,
  });
}

@immutable
class AssistantOrderItem {
  final String productId;
  final int quantity;
  final bool requiresConfiguration;

  const AssistantOrderItem({
    required this.productId,
    required this.quantity,
    required this.requiresConfiguration,
  });
}

@immutable
class AssistantAmbiguousMatch {
  final String text;
  final List<String> candidateNames;

  const AssistantAmbiguousMatch({
    required this.text,
    required this.candidateNames,
  });
}

@immutable
class AssistantInterpretation {
  final List<AssistantOrderItem> items;
  final List<String> unmatched;
  final List<AssistantAmbiguousMatch> ambiguous;
  final bool requiresConfirmation;

  const AssistantInterpretation({
    required this.items,
    required this.unmatched,
    required this.ambiguous,
    required this.requiresConfirmation,
  });
}
