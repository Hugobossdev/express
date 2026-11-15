import 'package:flutter/foundation.dart';

import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';
import '../validation/user_error_message.dart';

class EngagementController extends ChangeNotifier {
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  EngagementController(this._repo);
  final EngagementRepository _repo;

  LoadState notificationsState = LoadState.idle;
  List<AppNotification> notifications = [];
  int unreadNotificationCount = 0;
  String? notificationsError;

  LoadState loyaltyState = LoadState.idle;
  LoyaltyAccount? loyalty;
  List<LoyaltyEntry> loyaltyEntries = [];
  List<Coupon> coupons = [];
  String? loyaltyError;

  List<GroupOrderSession> groups = [];
  GroupOrderSession? activeGroup;
  List<MealSchedule> schedules = [];
  List<SubscriptionPlan> subscriptionPlans = [];
  List<MealSubscription> subscriptions = [];
  List<Product> recommendations = [];
  String? kitchenId;
  int _recommendationGeneration = 0;
  void setKitchen(String? value) {
    if (kitchenId == value) return;
    kitchenId = value;
    _recommendationGeneration++;
    recommendations = [];
    interpretation = null;
    notifyListeners();
  }

  AssistantInterpretation? interpretation;

  Future<void> loadNotifications() async {
    notificationsState = LoadState.loading;
    notificationsError = null;
    notifyListeners();
    try {
      notifications = await _repo.fetchNotifications();
      unreadNotificationCount = await _repo.fetchUnreadNotificationCount();
      notificationsState = LoadState.ready;
    } catch (e) {
      notificationsError = userErrorMessage(e);
      notificationsState = LoadState.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> markNotificationRead(String id) async {
    await _repo.markNotificationRead(id);
    final index = notifications.indexWhere((item) => item.id == id);
    if (index == -1) return;
    final item = notifications[index];
    if (item.readAt == null && unreadNotificationCount > 0) {
      unreadNotificationCount--;
    }
    notifications[index] = AppNotification(
      id: item.id,
      type: item.type,
      title: item.title,
      body: item.body,
      createdAt: item.createdAt,
      readAt: item.readAt ?? DateTime.now(),
      data: item.data,
    );
    notifyListeners();
  }

  Future<void> markAllNotificationsRead() async {
    await _repo.markAllNotificationsRead();
    notifications = [
      for (final item in notifications)
        AppNotification(
          id: item.id,
          type: item.type,
          title: item.title,
          body: item.body,
          createdAt: item.createdAt,
          readAt: item.readAt ?? DateTime.now(),
          data: item.data,
        ),
    ];
    unreadNotificationCount = 0;
    notifyListeners();
  }

  Future<void> loadLoyalty() async {
    loyaltyState = LoadState.loading;
    loyaltyError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repo.fetchLoyaltyAccount(),
        _repo.fetchLoyaltyEntries(),
        _repo.fetchCoupons(),
      ]);
      loyalty = results[0] as LoyaltyAccount;
      loyaltyEntries = results[1] as List<LoyaltyEntry>;
      coupons = results[2] as List<Coupon>;
      loyaltyState = LoadState.ready;
    } catch (e) {
      loyaltyError = userErrorMessage(e);
      loyaltyState = LoadState.error;
    } finally {
      notifyListeners();
    }
  }

  Future<Coupon> redeemReward(String rewardCode) async {
    final coupon = await _repo.redeemReward(rewardCode);
    coupons = [coupon, ...coupons];
    await loadLoyalty();
    return coupon;
  }

  Future<GroupOrderSession> createGroup(String name) async {
    final group = await _repo.createGroup(name);
    activeGroup = group;
    groups = [group, ...groups.where((item) => item.id != group.id)];
    notifyListeners();
    return group;
  }

  Future<GroupOrderSession> joinGroup(String code) async {
    final group = await _repo.joinGroup(code);
    activeGroup = group;
    groups = [group, ...groups.where((item) => item.id != group.id)];
    notifyListeners();
    return group;
  }

  Future<void> closeGroup(String id) async {
    await _repo.closeGroup(id);
    activeGroup = null;
    groups = groups
        .map(
          (group) => group.id == id
              ? GroupOrderSession(
                  id: group.id,
                  name: group.name,
                  code: group.code,
                  status: 'CLOSED',
                  expiresAt: group.expiresAt,
                  participants: group.participants,
                  sharedCheckoutAvailable: group.sharedCheckoutAvailable,
                )
              : group,
        )
        .toList(growable: false);
    notifyListeners();
  }

  final Map<String, bool> loading = {};
  final Map<String, String?> loadErrors = {};
  final Map<String, int> _loads = {};
  final Set<String> _mutations = {};
  bool actionBusy(String id) => _mutations.contains(id);
  Future<void> _load<T>(
    String name,
    Future<T> Function() fetch,
    void Function(T) apply,
  ) async {
    final generation = (_loads[name] ?? 0) + 1;
    _loads[name] = generation;
    loading[name] = true;
    loadErrors[name] = null;
    notifyListeners();
    try {
      final value = await fetch();
      if (!_disposed && _loads[name] == generation) apply(value);
    } catch (e) {
      if (!_disposed && _loads[name] == generation) {
        loadErrors[name] = 'Chargement impossible. Réessaie.';
      }
    } finally {
      if (!_disposed && _loads[name] == generation) {
        loading[name] = false;
        notifyListeners();
      }
    }
  }

  Future<void> _mutate(String id, Future<void> Function() action) async {
    if (!_mutations.add(id)) return;
    notifyListeners();
    try {
      await action();
    } finally {
      _mutations.remove(id);
      notifyListeners();
    }
  }

  Future<void> loadSchedules() =>
      _load('schedules', _repo.fetchSchedules, (value) => schedules = value);

  Future<MealSchedule> createSchedule({
    required String name,
    required int dayOfWeek,
    required String time,
  }) async {
    final schedule = await _repo.createSchedule(
      name: name,
      dayOfWeek: dayOfWeek,
      time: time,
    );
    schedules = [schedule, ...schedules];
    notifyListeners();
    return schedule;
  }

  Future<void> toggleSchedule(MealSchedule schedule, bool enabled) => _mutate(
    schedule.id,
    () async {
      final updated = await _repo.updateSchedule(schedule.id, enabled: enabled);
      schedules = schedules
          .map((item) => item.id == updated.id ? updated : item)
          .toList(growable: false);
      notifyListeners();
    },
  );

  Future<void> deleteSchedule(String id) async {
    await _repo.deleteSchedule(id);
    schedules = schedules
        .where((item) => item.id != id)
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> loadSubscriptions() => _load(
    'subscriptions',
    () => Future.wait([
      _repo.fetchSubscriptionPlans(),
      _repo.fetchSubscriptions(),
    ]),
    (value) {
      subscriptionPlans = value[0] as List<SubscriptionPlan>;
      subscriptions = value[1] as List<MealSubscription>;
    },
  );

  Future<MealSubscription> createSubscription(String plan) async {
    final subscription = await _repo.createSubscription(plan);
    subscriptions = [subscription, ...subscriptions];
    notifyListeners();
    return subscription;
  }

  Future<void> pauseSubscription(String id) => _mutate(id, () async {
    final updated = await _repo.pauseSubscription(id);
    _replaceSubscription(updated);
  });

  Future<void> cancelSubscription(String id) async {
    final updated = await _repo.cancelSubscription(id);
    _replaceSubscription(updated);
  }

  void _replaceSubscription(MealSubscription updated) {
    subscriptions = subscriptions
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> loadRecommendations({int? budget, String? tag}) async {
    final generation = ++_recommendationGeneration;
    await _load(
      'recommendations',
      () => _repo.fetchRecommendations(
        budget: budget,
        tag: tag,
        kitchenId: kitchenId,
      ),
      (value) {
        if (generation == _recommendationGeneration) recommendations = value;
      },
    );
  }

  Future<AssistantInterpretation> interpretOrder(String text) async {
    final generation = _recommendationGeneration;
    final result = await _repo.interpretOrder(text, kitchenId: kitchenId);
    if (_disposed || generation != _recommendationGeneration) {
      throw StateError('La zone a changé. Relance ta demande.');
    }
    interpretation = result;
    notifyListeners();
    return interpretation!;
  }
}
