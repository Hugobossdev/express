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

  List<Product> recommendations = [];
  String? kitchenId;
  int _recommendationGeneration = 0;
  void setKitchen(String? value) {
    if (kitchenId == value) return;
    kitchenId = value;
    _recommendationGeneration++;
    recommendations = [];
    notifyListeners();
  }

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

  final Map<String, bool> loading = {};
  final Map<String, String?> loadErrors = {};
  final Map<String, int> _loads = {};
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
}
