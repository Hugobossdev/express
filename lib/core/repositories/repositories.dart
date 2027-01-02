export '../models/payment_models.dart';
import '../models/availability.dart';
import '../models/payment_models.dart';
import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../models/order_models.dart';

/// Repository contracts. HTTP implementations consume the versioned Core API;
/// synthetic implementations are isolated under test/fixtures.
abstract class CatalogRepository {
  Future<List<Category>> fetchCategories();
  Future<List<Product>> fetchProducts({
    String? categoryId,
    String? query,
    String? kitchenId,
  });
  Future<Product> fetchProduct(String id);
}

abstract class PricingRepository {
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,

    /// Repas de l'abonnement à employer ; null : le plus possible.
    int? includedMeals,
  });

  /// Delivery windows of the address's kitchen for this basket; [date] is
  /// `YYYY-MM-DD`, or null for the first possible day. When that kitchen cannot
  /// serve [requestedTime] (null: now), another one may be offered.
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  });
  Future<Coupon?> validateCoupon(String code);
  Future<void> validateCustomization(CartItem item);
}

abstract class CartRepository {
  Future<List<CartItem>> load();
  Future<void> save(List<CartItem> items);
  bool get hasPendingMutation;
  Future<CartSnapshot> retryPending();
  Future<CartSnapshot> loadSnapshot();
  Future<CartSnapshot> saveSnapshot(List<CartItem> items);
  Future<CartSnapshot> reorder(String orderId);
  Future<List<CartItem>> takeGuestItems();

  /// Efface la copie disque du panier invité (choix résolu et panier enregistré).
  Future<void> clearGuestStore();
  void resetLocal();
}

abstract class OrderRepository {
  Future<List<CustomerOrder>> fetchOrders();
  Future<OrderPageResult<CustomerOrder>> fetchPage({String? before});
  Future<CustomerOrder> createOrder(
    CustomerOrder order, {
    String? quoteId,
    String? instructions,
  });
  Future<CustomerOrder?> fetchOrder(String orderId);
  Future<TrackingSnapshot> fetchTracking(String orderId);
  Future<PaymentOptions> fetchPaymentOptions();

  /// Server-side check of the latest payment attempt; never starts a payment.
  Future<PaymentRefresh> refreshPayment(String orderId);

  /// Starts a new payment attempt on [channel] (closing the previous one
  /// server-side). [phone] is required by Mobile Money channels, [otp] by Orange.
  /// Latest attempt started in this session for [orderId], so a rebuilt
  /// payment page resumes its waiting state.
  PaymentAttempt? latestAttempt(String orderId);

  Future<PaymentAttempt> startChannelPayment(
    String orderId, {
    required String channel,
    String? phone,
    String? otp,
  });
  Future<void> simulatePayment(String intentId, String outcome);
  OrderCreationAttempt? get creationAttempt;
  Future<CustomerOrder> retryOrderCreation();
  void acknowledgeCartConsumption(String orderId);
  Future<CustomerOrder> cancelOrder(String orderId, String reason);
}

abstract class AuthRepository {
  Future<Map<String, dynamic>> exportAccountData();
  Future<String> requestAccountDeletion();

  /// Sends a code; returns how long it stays valid when the server says so.
  Future<Duration?> requestOtp(String destination, {String channel = 'sms'});
  Future<bool> verifyOtp(String phone, String code);
  Future<AppUser?> fetchCurrentUser();
  Future<AppUser> saveProfile(AppUser user);

  /// Takes the session out of memory at once (sign-out); [logout] can still
  /// revoke it on the server afterwards.
  void detachSession();
  Future<void> logout();

  /// Sends a code to a new phone ([channel] `sms`) or e-mail of the account.
  Future<Duration?> requestContactChange(
    String destination, {
    required String channel,
  });

  /// Confirms the new contact with its code; returns the saved profile.
  Future<AppUser> verifyContactChange(String code);

  /// Uploads [bytes] as the profile picture, or removes it when null.
  Future<AppUser> updateAvatar(List<int>? bytes);

  /// Short-lived link to the profile picture, or null when there is none.
  Future<String?> fetchAvatarUrl();

  /// Active sign-ins of this account, most recent first.
  Future<List<AccountSession>> fetchSessions();

  /// Signs another device out (its whole refresh family is revoked).
  Future<void> revokeSession(String id);
  Future<Map<String, bool>> fetchNotificationPreferences();

  /// Channels the backend really operates (in-app, push, email, SMS).
  /// The app never shows a toggle for a channel that does not exist.
  Future<Map<String, bool>> fetchNotificationChannels();
  Future<Map<String, bool>> saveNotificationPreferences(
    Map<String, bool> preferences, {
    bool confirmMarketingConsent = false,
  });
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
  Future<SupportTicket> fetchTicket(String id);
  Future<SupportTicket> addMessage(String ticketId, String body);
  Future<SupportTicket> updateStatus(String ticketId, TicketStatus status);
  Future<BusinessContact> fetchBusinessContact();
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
  Future<List<Product>> fetchRecommendations({
    int? budget,
    String? tag,
    String? kitchenId,
  });
}

abstract class FavoritesRepository {
  Future<List<String>> fetch();
  Future<void> add(String productId);
  Future<void> remove(String productId);
}
