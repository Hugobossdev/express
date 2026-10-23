import 'account_state.dart';

import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';

class EngagementController extends AccountState {
  EngagementController(this._repo);
  @override
  void resetAccount() {
    invalidateAccount();
    notificationsState = LoadState.idle;
    notifications = [];
    unreadNotificationCount = 0;
    notificationsError = null;
    loyaltyState = LoadState.idle;
    loyalty = null;
    loyaltyEntries = [];
    coupons = [];
    loyaltyError = null;
    groups = [];
    activeGroup = null;
    schedules = [];
    subscriptionPlans = [];
    subscriptions = [];
    recommendations = [];
    interpretation = null;
    notifyListeners();
  }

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
  AssistantInterpretation? interpretation;

  Future<void> loadNotifications() async {
    final epoch = accountEpoch;
    notificationsState = LoadState.loading;
    notificationsError = null;
    notifyListeners();
    try {
      notifications = await accountRequest(() => _repo.fetchNotifications());
      unreadNotificationCount = await accountRequest(
        () => _repo.fetchUnreadNotificationCount(),
      );
      notificationsState = LoadState.ready;
    } catch (e) {
      if (e is AccountChanged) return;
      notificationsError = e.toString();
      notificationsState = LoadState.error;
    } finally {
      if (isCurrentAccount(epoch)) notifyListeners();
    }
  }

  Future<void> markNotificationRead(String id) async {
    await accountRequest(() => _repo.markNotificationRead(id));
    final index = notifications.indexWhere((item) => item.id == id);
    if (index == -1) return;
    final item = notifications[index];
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
    await accountRequest(() => _repo.markAllNotificationsRead());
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
    final epoch = accountEpoch;
    loyaltyState = LoadState.loading;
    loyaltyError = null;
    notifyListeners();
    try {
      final results = await accountRequest(
        () => Future.wait([
          _repo.fetchLoyaltyAccount(),
          _repo.fetchLoyaltyEntries(),
          _repo.fetchCoupons(),
        ]),
      );
      loyalty = results[0] as LoyaltyAccount;
      loyaltyEntries = results[1] as List<LoyaltyEntry>;
      coupons = results[2] as List<Coupon>;
      loyaltyState = LoadState.ready;
    } catch (e) {
      if (e is AccountChanged) return;
      loyaltyError = e.toString();
      loyaltyState = LoadState.error;
    } finally {
      if (isCurrentAccount(epoch)) notifyListeners();
    }
  }

  Future<Coupon> redeemReward(String rewardCode) async {
    final coupon = await accountRequest(() => _repo.redeemReward(rewardCode));
    coupons = [coupon, ...coupons];
    await loadLoyalty();
    return coupon;
  }

  Future<GroupOrderSession> createGroup(String name) async {
    final group = await accountRequest(() => _repo.createGroup(name));
    activeGroup = group;
    groups = [group, ...groups.where((item) => item.id != group.id)];
    notifyListeners();
    return group;
  }

  Future<GroupOrderSession> joinGroup(String code) async {
    final group = await accountRequest(() => _repo.joinGroup(code));
    activeGroup = group;
    groups = [group, ...groups.where((item) => item.id != group.id)];
    notifyListeners();
    return group;
  }

  Future<void> closeGroup(String id) async {
    await accountRequest(() => _repo.closeGroup(id));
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

  Future<void> loadSchedules() async {
    try {
      schedules = await accountRequest(() => _repo.fetchSchedules());
      notifyListeners();
    } on AccountChanged {
      return;
    }
  }

  Future<MealSchedule> createSchedule({
    required String name,
    required int dayOfWeek,
    required String time,
  }) async {
    final schedule = await accountRequest(
      () => _repo.createSchedule(name: name, dayOfWeek: dayOfWeek, time: time),
    );
    schedules = [schedule, ...schedules];
    notifyListeners();
    return schedule;
  }

  Future<void> toggleSchedule(MealSchedule schedule, bool enabled) async {
    final updated = await accountRequest(
      () => _repo.updateSchedule(schedule.id, enabled: enabled),
    );
    schedules = schedules
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> deleteSchedule(String id) async {
    await accountRequest(() => _repo.deleteSchedule(id));
    schedules = schedules
        .where((item) => item.id != id)
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> loadSubscriptions() async {
    try {
      final results = await accountRequest(
        () => Future.wait([
          _repo.fetchSubscriptionPlans(),
          _repo.fetchSubscriptions(),
        ]),
      );
      subscriptionPlans = results[0] as List<SubscriptionPlan>;
      subscriptions = results[1] as List<MealSubscription>;
      notifyListeners();
    } on AccountChanged {
      return;
    }
  }

  Future<MealSubscription> createSubscription(String plan) async {
    final subscription = await accountRequest(
      () => _repo.createSubscription(plan),
    );
    subscriptions = [subscription, ...subscriptions];
    notifyListeners();
    return subscription;
  }

  Future<void> pauseSubscription(String id) async {
    final updated = await accountRequest(() => _repo.pauseSubscription(id));
    _replaceSubscription(updated);
  }

  Future<void> cancelSubscription(String id) async {
    final updated = await accountRequest(() => _repo.cancelSubscription(id));
    _replaceSubscription(updated);
  }

  void _replaceSubscription(MealSubscription updated) {
    subscriptions = subscriptions
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
    notifyListeners();
  }

  Future<void> loadRecommendations({int? budget, String? tag}) async {
    try {
      recommendations = await accountRequest(
        () => _repo.fetchRecommendations(budget: budget, tag: tag),
      );
      notifyListeners();
    } on AccountChanged {
      return;
    }
  }

  Future<AssistantInterpretation> interpretOrder(String text) async {
    interpretation = await accountRequest(() => _repo.interpretOrder(text));
    notifyListeners();
    return interpretation!;
  }
}
