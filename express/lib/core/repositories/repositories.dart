import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../models/order_models.dart';

/// Repository contracts. HTTP implementations consume the versioned Core API;
/// mock implementations remain available only behind explicit demo mode.
abstract class CatalogRepository {
  Future<List<Category>> fetchCategories();
  Future<List<Product>> fetchProducts({String? categoryId, String? query});
  Future<Product> fetchProduct(String id);
}

abstract class PricingRepository {
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? instructions,
  });
  Future<Coupon?> validateCoupon(String code);
  Future<void> validateCustomization(CartItem item);
}

abstract class CartRepository {
  Future<List<CartItem>> load();
  Future<void> save(List<CartItem> items);
}

abstract class OrderRepository {
  Future<void> reorder(String orderId);
  Future<List<DemoOrder>> fetchOrders();
  Future<DemoOrder> createOrder(DemoOrder order, {String? quoteId});
  Future<DemoOrder> advance(String orderId);
  Future<DemoOrder?> fetchOrder(String orderId);
  Future<TrackingSnapshot> fetchTracking(String orderId);
  Future<Uri> resumePayment(String orderId);
  Future<DemoOrder> cancelOrder(String orderId, String reason);
}

class OrderPage {
  const OrderPage(this.items, {this.nextCursor});
  final List<DemoOrder> items;
  final String? nextCursor;
}

abstract class PaginatedOrderRepository {
  Future<OrderPage> fetchOrderPage({String? before});
}

abstract class AuthRepository {
  Future<Map<String, dynamic>> exportAccountData();
  Future<String> requestAccountDeletion();
  Future<void> requestOtp(String destination, {String channel = 'sms'});
  Future<bool> verifyOtp(String phone, String code);
  Future<AppUser?> fetchCurrentUser();
  Future<AppUser> saveProfile(AppUser user);
  Future<void> logout();
  Future<Map<String, bool>> fetchNotificationPreferences();
  Future<Map<String, bool>> saveNotificationPreferences(
    Map<String, bool> preferences,
  );
}

abstract class DeliveryRepository {
  Future<List<DeliveryZone>> fetchZones();
  Future<List<Address>> fetchAddresses();
  Future<Address> upsertAddress(Address address);
  Future<void> deleteAddress(String id);
}

abstract class SupportRepository {
  Future<List<SupportTicket>> fetchTickets();
  Future<SupportTicket> createTicket(
    String subject,
    String body, {
    String? orderId,
  });
  Future<SupportTicket> addMessage(String ticketId, String body);
  Future<SupportTicket> updateStatus(String ticketId, TicketStatus status);
}

abstract class EngagementRepository {
  Future<List<String>> fetchFavoriteProductIds();
  Future<void> addFavorite(String productId);
  Future<void> removeFavorite(String productId);
  Future<List<AppNotification>> fetchNotifications();
  Future<int> fetchUnreadNotificationCount();
  Future<void> markNotificationRead(String id);
  Future<void> markAllNotificationsRead();
  Future<LoyaltyAccount> fetchLoyaltyAccount();
  Future<List<LoyaltyEntry>> fetchLoyaltyEntries();
  Future<List<Coupon>> fetchCoupons();
  Future<Coupon> redeemReward(String rewardCode);
  Future<GroupOrderSession> createGroup(
    String name, {
    int expiresInMinutes = 1440,
  });
  Future<GroupOrderSession> joinGroup(String code);
  Future<void> closeGroup(String id);
  Future<List<MealSchedule>> fetchSchedules();
  Future<MealSchedule> createSchedule({
    required String name,
    required int dayOfWeek,
    required String time,
    List<ScheduledMealItem> items = const [],
  });
  Future<MealSchedule> updateSchedule(String id, {bool? enabled});
  Future<void> deleteSchedule(String id);
  Future<List<SubscriptionPlan>> fetchSubscriptionPlans();
  Future<List<MealSubscription>> fetchSubscriptions();
  Future<MealSubscription> createSubscription(String plan);
  Future<MealSubscription> pauseSubscription(String id);
  Future<MealSubscription> cancelSubscription(String id);
  Future<List<Product>> fetchRecommendations({int? budget, String? tag});
  Future<AssistantInterpretation> interpretOrder(String text);
}

abstract class FavoritesRepository {
  Future<List<String>> fetch();
  Future<void> add(String productId);
  Future<void> remove(String productId);
}

/// Toggle to exercise the error states of the UI.
class MockFailureSwitches {
  static bool catalogFails = false;
  static bool offline = false;
}

/// Guest memory must never become the next authenticated account's cart.
abstract class AccountScopedCartRepository {
  void discardGuestCart();
}

abstract class AccountScopedAuthRepository {
  void invalidatePendingAuthentication();
  Future<void> logoutAfterDeviceCleanup(Future<void> cleanup);
}

abstract class RestorableAuthRepository {
  Future<bool> restoreSession();
}
