import 'dart:math';

import 'package:miadounou/core/data/app_images.dart';

import 'demo_catalog.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/engagement_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';

class MockFailureSwitches {
  static bool catalogFails = false;
  static bool offline = false;
}

const Duration _kShortDelay = Duration(milliseconds: 420);
const Duration _kLongDelay = Duration(milliseconds: 900);

class MockApiException implements Exception {
  final String message;
  MockApiException(this.message);
  @override
  String toString() => message;
}

void _guardOffline() {
  if (MockFailureSwitches.offline) {
    throw MockApiException(
      'Réseau indisponible (simulation). Vérifie ta connexion.',
    );
  }
}

class MockCatalogRepository implements CatalogRepository {
  final List<Product> _products = DemoCatalog.products();

  @override
  Future<List<Category>> fetchCategories() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    return DemoCatalog.categories;
  }

  @override
  Future<List<Product>> fetchProducts({
    String? categoryId,
    String? query,
    String? kitchenId,
  }) async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    if (MockFailureSwitches.catalogFails) {
      throw MockApiException(
        'Le catalogue n\'a pas pu être chargé (erreur simulée).',
      );
    }
    final q = query?.trim().toLowerCase();
    return _products.where((p) {
      final matchCat = categoryId == null || p.categoryId == categoryId;
      final matchQuery =
          q == null ||
          q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.shortDescription.toLowerCase().contains(q) ||
          p.tags.any((t) => t.contains(q));
      return matchCat && matchQuery;
    }).toList();
  }

  @override
  Future<Product> fetchProduct(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 260));
    _guardOffline();
    return _products.firstWhere(
      (p) => p.id == id,
      orElse: () => throw MockApiException('Produit introuvable.'),
    );
  }
}

class MockPricingRepository implements PricingRepository {
  static const int serviceFeeRate = 0; // no hidden fee in the demo
  static const int packagingFee = 300;

  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final subtotal = items.fold<int>(0, (s, i) => s + i.lineTotal);
    var delivery = zone?.served == true ? zone!.deliveryFee : 0;
    var discount = 0;
    if (coupon != null) {
      if (coupon.freeDelivery) delivery = 0;
      discount = coupon.discount;
    }
    final service = items.isEmpty ? 0 : packagingFee;
    return PriceQuote(
      subtotal: subtotal,
      deliveryFee: delivery,
      serviceFee: service,
      discount: discount.clamp(0, subtotal),
    );
  }

  @override
  Future<Coupon?> validateCoupon(String code) async {
    await Future<void>.delayed(_kShortDelay);
    final normalized = code.trim().toUpperCase();
    for (final c in DemoCatalog.coupons) {
      if (c.code == normalized) return c;
    }
    return null;
  }

  @override
  Future<void> validateCustomization(CartItem item) async {
    await Future<void>.delayed(_kShortDelay);
  }
}

class MockCartRepository implements CartRepository {
  @override
  bool get hasPendingMutation => false;
  @override
  Future<CartSnapshot> retryPending() => loadSnapshot();
  @override
  Future<CartSnapshot> loadSnapshot() async => CartSnapshot(await load());
  @override
  Future<CartSnapshot> saveSnapshot(List<CartItem> items) async {
    await save(items);
    return CartSnapshot(await load());
  }

  @override
  Future<CartSnapshot> reorder(String orderId) async =>
      throw MockApiException('La reprise fidèle nécessite le serveur.');
  @override
  Future<List<CartItem>> takeGuestItems() async => const [];
  @override
  Future<void> clearGuestStore() async {}
  @override
  void resetLocal() {
    _items = [];
  }

  List<CartItem> _items = [];

  @override
  Future<List<CartItem>> load() async => List.unmodifiable(_items);

  @override
  Future<void> save(List<CartItem> items) async => _items = List.of(items);
}

class MockOrderRepository implements OrderRepository {
  @override
  Future<PaymentRefresh> refreshPayment(String orderId) async =>
      const PaymentRefresh(paymentStatus: PaymentStatus.pending);
  @override
  PaymentAttempt? latestAttempt(String orderId) => null;
  @override
  Future<PaymentAttempt> startChannelPayment(
    String orderId, {
    required String channel,
    String? phone,
    String? otp,
  }) async => throw MockApiException('Aucun paiement réel en démonstration.');
  @override
  OrderCreationAttempt? get creationAttempt => null;
  @override
  void acknowledgeCartConsumption(String orderId) {}
  @override
  Future<CustomerOrder> retryOrderCreation() async =>
      throw MockApiException('Aucune création à vérifier.');
  @override
  Future<PaymentOptions> fetchPaymentOptions() async =>
      const PaymentOptions(provider: 'mock', mode: PaymentMode.simulation);
  @override
  Future<void> simulatePayment(String intentId, String outcome) async =>
      throw MockApiException('Aucun paiement backend en démonstration.');
  @override
  Future<OrderPageResult<CustomerOrder>> fetchPage({String? before}) async =>
      OrderPageResult(before == null ? await fetchOrders() : []);

  @override
  Future<PaymentLaunch> resumePayment(String orderId) async {
    throw MockApiException('Aucun paiement réel en démonstration.');
  }

  @override
  Future<CustomerOrder> cancelOrder(String orderId, String reason) async {
    _guardOffline();
    _seed();
    final index = _orders.indexWhere((order) => order.id == orderId);
    if (index < 0) throw MockApiException('Commande introuvable.');
    final order = _orders[index];
    if (order.isTerminated ||
        order.productionStatus != ProductionStatus.queued) {
      throw MockApiException('Cette commande ne peut plus être annulée.');
    }
    final cancelled = order.copyWith(
      deliveryStatus: DeliveryStatus.cancelled,
      paymentStatus: order.paymentStatus == PaymentStatus.paid
          ? PaymentStatus.refunded
          : order.paymentStatus,
    );
    _orders[index] = cancelled;
    return cancelled;
  }

  final List<CustomerOrder> _orders = [];
  bool _seeded = false;

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final now = DateTime.now();
    final address = Address(
      id: 'addr_demo_1',
      userId: 'user_demo',
      label: 'Maison',
      line1: 'Rue des Jardins, Résidence Akwaba',
      district: 'Cocody',
      city: 'Abidjan',
      zoneId: 'zone_cocody',
      isDefault: true,
      createdAt: now.subtract(const Duration(days: 40)),
      updatedAt: now.subtract(const Duration(days: 40)),
    );
    _orders.addAll([
      CustomerOrder(
        id: 'DEMO-4821',
        userId: 'user_demo',
        items: const [
          OrderItem(
            id: 'oi_1',
            productName: 'Bol Miadounou',
            imageAsset: AppImages.jollof,
            details: 'Riz parfumé • Poulet braisé • Sauce tomate maison',
            unitPrice: 5000,
            quantity: 1,
          ),
          OrderItem(
            id: 'oi_2',
            productName: 'Jus d\'orange pressé',
            imageAsset: AppImages.juice,
            details: '50 cl',
            unitPrice: 1000,
            quantity: 2,
          ),
        ],
        address: address,
        subtotal: 7000,
        deliveryFee: 1000,
        serviceFee: 300,
        paymentMethodLabel: 'Mobile Money (simulation)',
        paymentStatus: PaymentStatus.paid,
        productionStatus: ProductionStatus.preparing,
        deliveryStatus: DeliveryStatus.waiting,
        createdAt: now.subtract(const Duration(minutes: 12)),
        updatedAt: now.subtract(const Duration(minutes: 3)),
      ),
      CustomerOrder(
        id: 'DEMO-4712',
        userId: 'user_demo',
        items: const [
          OrderItem(
            id: 'oi_3',
            productName: 'Burger Express',
            imageAsset: AppImages.skewers,
            details: 'Pain brioché • Double steak • Cheddar • BBQ fumée',
            unitPrice: 6700,
            quantity: 1,
          ),
          OrderItem(
            id: 'oi_4',
            productName: 'Frites maison',
            imageAsset: AppImages.plantain,
            details: 'Grande portion',
            unitPrice: 2300,
            quantity: 1,
          ),
        ],
        address: address,
        subtotal: 9000,
        deliveryFee: 1000,
        serviceFee: 300,
        discount: 1000,
        paymentMethodLabel: 'Espèces à la livraison (simulation)',
        paymentStatus: PaymentStatus.paid,
        productionStatus: ProductionStatus.ready,
        deliveryStatus: DeliveryStatus.delivered,
        createdAt: now.subtract(const Duration(days: 3, hours: 2)),
        updatedAt: now.subtract(const Duration(days: 3, hours: 1)),
      ),
      CustomerOrder(
        id: 'DEMO-4590',
        userId: 'user_demo',
        items: const [
          OrderItem(
            id: 'oi_5',
            productName: 'Poisson braisé entier',
            imageAsset: AppImages.fish,
            details: 'Grande portion',
            unitPrice: 8500,
            quantity: 1,
          ),
        ],
        address: address,
        subtotal: 8500,
        deliveryFee: 1200,
        serviceFee: 300,
        paymentMethodLabel: 'Carte de démonstration',
        paymentStatus: PaymentStatus.failed,
        productionStatus: ProductionStatus.queued,
        deliveryStatus: DeliveryStatus.cancelled,
        createdAt: now.subtract(const Duration(days: 9)),
        updatedAt: now.subtract(const Duration(days: 9)),
      ),
    ]);
  }

  @override
  Future<List<CustomerOrder>> fetchOrders() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    _seed();
    final sorted = List<CustomerOrder>.of(_orders)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted;
  }

  @override
  Future<CustomerOrder?> fetchOrder(String orderId) async {
    _seed();
    try {
      return _orders.firstWhere((o) => o.id == orderId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CustomerOrder> createOrder(
    CustomerOrder order, {
    String? quoteId,
    String? instructions,
  }) async {
    await Future<void>.delayed(_kLongDelay);
    _seed();
    _orders.insert(0, order);
    return order;
  }

  @override
  Future<TrackingSnapshot> fetchTracking(String orderId) async =>
      TrackingSnapshot(orderId: orderId, deliveryStatus: 'DEMO');

  static String newDemoId() {
    final rnd = Random(DateTime.now().millisecondsSinceEpoch);
    return 'DEMO-${(1000 + rnd.nextInt(8999))}';
  }
}

class MockAuthRepository implements AuthRepository {
  @override
  Future<Map<String, dynamic>> exportAccountData() async {
    _guardOffline();
    return {'demo': true, 'profile': (await fetchCurrentUser())?.toJson()};
  }

  @override
  Future<String> requestAccountDeletion() async {
    throw MockApiException('Aucune demande réelle en mode démonstration.');
  }

  Map<String, bool> _preferences = {};
  Map<String, bool> channels = const {
    'inApp': true,
    'push': true,
    'email': false,
    'sms': false,
  };
  @override
  Future<Map<String, bool>> fetchNotificationChannels() async {
    _guardOffline();
    return Map.of(channels);
  }

  @override
  Future<Map<String, bool>> fetchNotificationPreferences() async {
    _guardOffline();
    return Map.of(_preferences);
  }

  @override
  Future<Map<String, bool>> saveNotificationPreferences(
    Map<String, bool> preferences, {
    bool confirmMarketingConsent = false,
  }) async {
    _guardOffline();
    _preferences = Map.of(preferences);
    return Map.of(_preferences);
  }

  /// Demo-only OTP. This never secures a real session.
  static const String demoOtp = '000000';

  @override
  Future<Duration?> requestOtp(
    String destination, {
    String channel = 'sms',
  }) async {
    await Future<void>.delayed(_kLongDelay);
    _guardOffline();
    return const Duration(minutes: 5);
  }

  /// Test sessions: the current device and one other.
  List<AccountSession> sessions = [
    AccountSession(
      id: 'session-current',
      signedInAt: DateTime.utc(2026, 11, 30, 9),
      lastActiveAt: DateTime.utc(2026, 12, 2, 8),
      current: true,
    ),
    AccountSession(
      id: 'session-other',
      signedInAt: DateTime.utc(2026, 11, 1, 18),
      lastActiveAt: DateTime.utc(2026, 11, 20, 12),
      current: false,
    ),
  ];

  @override
  Future<List<AccountSession>> fetchSessions() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    return List.of(sessions);
  }

  @override
  Future<void> revokeSession(String id) async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    sessions = sessions.where((s) => s.id != id).toList();
  }

  @override
  Future<bool> verifyOtp(String phone, String code) async {
    await Future<void>.delayed(_kShortDelay);
    return code.trim() == demoOtp;
  }

  @override
  Future<AppUser?> fetchCurrentUser() async => AppUser(
    id: 'user_demo',
    fullName: 'Client Démo',
    phone: '+225 00 00 00 00',
    email: 'demo@miadounou.app',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );

  @override
  Future<AppUser> saveProfile(AppUser user) async {
    await Future<void>.delayed(_kShortDelay);
    return user;
  }

  @override
  Future<void> logout() async {}

  /// Test contact change: the pending destination and its channel.
  (String, String)? pendingContact;
  String? avatarFileId;

  @override
  Future<Duration?> requestContactChange(
    String destination, {
    required String channel,
  }) async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    pendingContact = (destination, channel);
    return const Duration(minutes: 5);
  }

  @override
  Future<AppUser> verifyContactChange(String code) async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    final pending = pendingContact;
    if (pending == null || code != demoOtp) {
      throw const ApiException(
        'Code incorrect ou expiré.',
        statusCode: 400,
        code: 'OTP_INVALID',
      );
    }
    pendingContact = null;
    final user = (await fetchCurrentUser())!;
    return pending.$2 == 'email'
        ? user.copyWith(email: pending.$1)
        : user.copyWith(phone: pending.$1);
  }

  @override
  Future<AppUser> updateAvatar(List<int>? bytes) async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    avatarFileId = bytes == null ? null : 'avatar-test';
    final user = (await fetchCurrentUser())!;
    return AppUser(
      id: user.id,
      fullName: user.fullName,
      phone: user.phone,
      email: user.email,
      avatarFileId: avatarFileId,
      createdAt: user.createdAt,
      updatedAt: user.updatedAt,
    );
  }

  @override
  Future<String?> fetchAvatarUrl() async => null;
}

class MockDeliveryRepository implements DeliveryRepository {
  final List<Address> _addresses = [];
  bool _seeded = false;

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final now = DateTime.now();
    _addresses.addAll([
      Address(
        id: 'addr_demo_1',
        userId: 'user_demo',
        label: 'Maison',
        line1: 'Rue des Jardins, Résidence Akwaba',
        district: 'Cocody',
        city: 'Abidjan',
        zoneId: 'zone_cocody',
        instructions: 'Portail bleu, appeler en arrivant',
        isDefault: true,
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 40)),
      ),
      Address(
        id: 'addr_demo_2',
        userId: 'user_demo',
        label: 'Bureau',
        line1: 'Immeuble Alpha 2000, 4e étage',
        district: 'Plateau',
        city: 'Abidjan',
        zoneId: 'zone_plateau',
        createdAt: now.subtract(const Duration(days: 12)),
        updatedAt: now.subtract(const Duration(days: 12)),
      ),
    ]);
  }

  @override
  Future<List<DeliveryZone>> fetchZones() async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return DemoCatalog.zones;
  }

  @override
  Future<List<Address>> fetchAddresses() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    _seed();
    return List.unmodifiable(_addresses);
  }

  @override
  Future<Address> upsertAddress(Address address) async {
    await Future<void>.delayed(const Duration(milliseconds: 320));
    _seed();
    final index = _addresses.indexWhere((a) => a.id == address.id);
    if (index == -1) {
      _addresses.add(address);
    } else {
      _addresses[index] = address;
    }
    if (address.isDefault) {
      for (var i = 0; i < _addresses.length; i++) {
        if (_addresses[i].id != address.id && _addresses[i].isDefault) {
          _addresses[i] = _addresses[i].copyWith(isDefault: false);
        }
      }
    }
    return address;
  }

  @override
  Future<void> deleteAddress(String id) async {
    await Future<void>.delayed(const Duration(milliseconds: 240));
    _addresses.removeWhere((a) => a.id == id);
  }
}

class MockSupportRepository implements SupportRepository {
  final List<SupportTicket> _tickets = [];
  bool _seeded = false;

  void _seed() {
    if (_seeded) return;
    _seeded = true;
    final now = DateTime.now();
    _tickets.add(
      SupportTicket(
        id: 'TCK-2201',
        subject: 'Article manquant sur la commande DEMO-4712',
        orderId: 'DEMO-4712',
        status: TicketStatus.inProgress,
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 2)),
        messages: [
          SupportMessage(
            id: 'm1',
            body: 'Bonjour, il manquait la portion de frites dans ma commande.',
            fromUser: true,
            createdAt: now.subtract(const Duration(days: 3)),
          ),
          SupportMessage(
            id: 'm2',
            body: 'Bonjour, merci pour votre signalement. Notre équipe vérifie la préparation et revient vers vous. (Réponse de démonstration)',
            fromUser: false,
            createdAt: now.subtract(const Duration(days: 2, hours: 20)),
          ),
        ],
      ),
    );
  }

  @override
  Future<List<SupportTicket>> fetchTickets() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    _seed();
    final sorted = List<SupportTicket>.of(_tickets)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sorted;
  }

  @override
  Future<SupportTicket> createTicket(
    String subject,
    String body, {
    String? orderId,
  }) async {
    await Future<void>.delayed(_kLongDelay);
    _seed();
    final now = DateTime.now();
    final ticket = SupportTicket(
      id: 'TCK-${2300 + _tickets.length}',
      subject: subject,
      orderId: orderId,
      status: TicketStatus.open,
      createdAt: now,
      updatedAt: now,
      messages: [
        SupportMessage(
          id: 'm_${now.millisecondsSinceEpoch}',
          body: body,
          fromUser: true,
          createdAt: now,
        ),
        SupportMessage(
          id: 'm_${now.millisecondsSinceEpoch + 1}',
          body: 'Votre réclamation a bien été enregistrée (mode démonstration). Un conseiller vous répond sous 24 h.',
          fromUser: false,
          createdAt: now.add(const Duration(seconds: 2)),
        ),
      ],
    );
    _tickets.insert(0, ticket);
    return ticket;
  }

  @override
  Future<SupportTicket> fetchTicket(String id) async {
    _seed();
    final index = _tickets.indexWhere((t) => t.id == id);
    if (index == -1) throw MockApiException('Ticket introuvable.');
    return _tickets[index];
  }

  @override
  Future<SupportTicket> addMessage(String ticketId, String body) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final index = _tickets.indexWhere((t) => t.id == ticketId);
    if (index == -1) throw MockApiException('Ticket introuvable.');
    final now = DateTime.now();
    final t = _tickets[index];
    final updated = t.copyWith(
      status: t.status == TicketStatus.resolved
          ? TicketStatus.inProgress
          : t.status,
      messages: [
        ...t.messages,
        SupportMessage(
          id: 'm_${now.millisecondsSinceEpoch}',
          body: body,
          fromUser: true,
          createdAt: now,
        ),
        SupportMessage(
          id: 'm_${now.millisecondsSinceEpoch + 1}',
          body: 'Message reçu. Réponse automatique de démonstration.',
          fromUser: false,
          createdAt: now.add(const Duration(seconds: 1)),
        ),
      ],
    );
    _tickets[index] = updated;
    return updated;
  }

  @override
  Future<SupportTicket> updateStatus(
    String ticketId,
    TicketStatus status,
  ) async {
    final index = _tickets.indexWhere((t) => t.id == ticketId);
    if (index == -1) throw MockApiException('Ticket introuvable.');
    final updated = _tickets[index].copyWith(status: status);
    _tickets[index] = updated;
    return updated;
  }
}

class MockEngagementRepository
    implements EngagementRepository, FavoritesRepository {
  final Set<String> _favorites = <String>{};

  @override
  Future<List<String>> fetchFavoriteProductIds() async {
    await Future<void>.delayed(_kShortDelay);
    _guardOffline();
    return _favorites.toList(growable: false);
  }

  @override
  Future<List<String>> fetch() => fetchFavoriteProductIds();

  @override
  Future<void> addFavorite(String productId) async {
    _favorites.add(productId);
  }

  @override
  Future<void> add(String productId) => addFavorite(productId);

  @override
  Future<void> removeFavorite(String productId) async {
    _favorites.remove(productId);
  }

  @override
  Future<void> remove(String productId) => removeFavorite(productId);

  @override
  Future<List<AppNotification>> fetchNotifications() async => const [];

  @override
  Future<void> markNotificationRead(String id) async {}

  @override
  Future<int> fetchUnreadNotificationCount() async => 0;

  @override
  Future<void> markAllNotificationsRead() async {}

  @override
  Future<LoyaltyAccount> fetchLoyaltyAccount() async => const LoyaltyAccount(
    points: 420,
    rewards: [
      LoyaltyReward(
        code: 'FREE_DRINK',
        label: 'Boisson offerte',
        points: 250,
        available: true,
        checkoutRedemptionAvailable: false,
      ),
      LoyaltyReward(
        code: 'FREE_DELIVERY',
        label: 'Livraison offerte',
        points: 500,
        available: true,
        checkoutRedemptionAvailable: true,
      ),
      LoyaltyReward(
        code: 'SIGNATURE_BOWL',
        label: 'Bol signature offert',
        points: 1000,
        available: true,
        checkoutRedemptionAvailable: false,
      ),
    ],
  );

  @override
  Future<List<LoyaltyEntry>> fetchLoyaltyEntries() async => const [];

  @override
  Future<List<Coupon>> fetchCoupons() async => DemoCatalog.coupons;

  @override
  Future<Coupon> redeemReward(String rewardCode) async {
    if (rewardCode != 'FREE_DELIVERY') {
      throw MockApiException('Récompense non disponible en démonstration.');
    }
    return const Coupon(
      code: 'MIA-DEMO-FREE',
      label: 'Livraison offerte',
      freeDelivery: true,
    );
  }

  @override
  Future<List<MealSchedule>> fetchSchedules() async => const [];

  @override
  Future<MealSchedule> createSchedule({
    required String name,
    required int dayOfWeek,
    required String time,
    List<ScheduledMealItem> items = const [],
  }) async {
    return MealSchedule(
      id: 'demo-schedule-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      dayOfWeek: dayOfWeek,
      time: time,
      timezone: 'Africa/Abidjan',
      enabled: true,
      items: items,
      automaticOrderingAvailable: false,
    );
  }

  @override
  Future<MealSchedule> updateSchedule(String id, {bool? enabled}) async {
    return MealSchedule(
      id: id,
      name: 'Repas démo',
      dayOfWeek: 1,
      time: '12:30',
      timezone: 'Africa/Abidjan',
      enabled: enabled ?? true,
      items: const [],
      automaticOrderingAvailable: false,
    );
  }

  @override
  Future<void> deleteSchedule(String id) async {}

  @override
  Future<List<SubscriptionPlan>> fetchSubscriptionPlans() async => const [
    SubscriptionPlan(
      code: 'ESSENTIEL',
      name: 'Essentiel',
      price: 8500,
      mealsPerWeek: 2,
      currency: 'XOF',
      billingPeriod: 'WEEK',
      paymentIntegrationAvailable: false,
    ),
    SubscriptionPlan(
      code: 'CONFORT',
      name: 'Confort',
      price: 19500,
      mealsPerWeek: 5,
      currency: 'XOF',
      billingPeriod: 'WEEK',
      paymentIntegrationAvailable: false,
    ),
    SubscriptionPlan(
      code: 'TRIBU',
      name: 'Tribu',
      price: 36000,
      mealsPerWeek: 10,
      currency: 'XOF',
      billingPeriod: 'WEEK',
      paymentIntegrationAvailable: false,
    ),
  ];

  @override
  Future<List<MealSubscription>> fetchSubscriptions() async => const [];

  @override
  Future<MealSubscription> createSubscription(String plan) async {
    return MealSubscription(
      id: 'demo-subscription',
      plan: plan,
      status: 'PENDING_PAYMENT',
      price: 0,
      mealsPerWeek: 0,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<MealSubscription> pauseSubscription(String id) =>
      createSubscription('ESSENTIEL');

  @override
  Future<MealSubscription> cancelSubscription(String id) =>
      createSubscription('ESSENTIEL');

  @override
  Future<List<Product>> fetchRecommendations({
    int? budget,
    String? tag,
    String? kitchenId,
  }) async {
    return DemoCatalog.products()
        .where(
          (product) =>
              (budget == null || product.basePrice <= budget) &&
              (tag == null || product.tags.contains(tag)),
        )
        .take(4)
        .toList(growable: false);
  }
}
