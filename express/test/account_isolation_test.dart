import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/engagement_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';

void login(HttpApiClient api, String owner) {
  api.setTokens({'accessToken': owner, 'refreshToken': 'refresh-$owner'});
  api.identifyAccount(owner);
}

http.Response jsonResponse(Object value) => http.Response(
  jsonEncode(value),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('device cleanup precedes remote revocation while local tokens disappear immediately', () async {
    final cleanup = Completer<void>();
    var revocations = 0;
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        revocations++;
        expect(request.headers['Authorization'], 'Bearer A');
        return jsonResponse({});
      }),
    );
    login(api, 'A');
    final pending = HttpAuthRepository(api)
        .logoutAfterDeviceCleanup(cleanup.future);
    expect(api.accessToken, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(revocations, 0);
    cleanup.complete();
    await pending;
    expect(revocations, 1);
  });

  test(
    'public catalog still publishes after an account reset during loading',
    () async {
      final repository = _Catalog();
      final catalog = CatalogController(repository);
      var notifications = 0;
      catalog.addListener(() => notifications++);
      final pending = catalog.load();
      catalog.resetAccount();
      final beforeCompletion = notifications;
      repository.reply.complete(DemoCatalog.products());
      await pending;
      expect(catalog.state, LoadState.ready);
      expect(catalog.products, isNotEmpty);
      expect(notifications, greaterThan(beforeCompletion));
      catalog.dispose();
    },
  );

  test(
    'obsolete quote cannot overwrite a newer quote or a cleared account',
    () async {
      final pricing = _Pricing();
      final cart = CartController(cart: MockCartRepository(), pricing: pricing);
      final first = cart.refreshQuote();
      final second = cart.refreshQuote();
      pricing.replies[1].complete(
        const PriceQuote(subtotal: 200, deliveryFee: 0, serviceFee: 0),
      );
      await second;
      pricing.replies[0].complete(
        const PriceQuote(subtotal: 100, deliveryFee: 0, serviceFee: 0),
      );
      await first;
      expect(cart.quote.subtotal, 200);
      final third = cart.refreshQuote();
      cart.resetAccount();
      pricing.replies[2].complete(
        const PriceQuote(subtotal: 300, deliveryFee: 0, serviceFee: 0),
      );
      await third;
      expect(cart.quote.subtotal, 0);
      expect(cart.quoteError, isNull);
      cart.dispose();
    },
  );

  test('logout removes live credentials before remote completion; B survives a late failure', () async {
    final reply = Completer<http.Response>();
    final purged = <String?>[];
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) {
        expect(request.headers['Authorization'], 'Bearer A');
        return reply.future;
      }),
    );
    login(api, 'A');
    final auth = HttpAuthRepository(
      api,
      onLogout: (owner) async {
        purged.add(owner);
      },
    );
    final pending = auth.logout();
    final assertion = expectLater(pending, throwsA(isA<ApiException>()));
    expect(api.accessToken, isNull);
    expect(api.accountId, isNull);
    expect(purged, ['A']);
    login(api, 'B');
    reply.complete(http.Response('unavailable', 503));
    await assertion;
    expect(api.accessToken, 'B');
    expect(api.accountId, 'B');
    expect(purged, ['A']);
  });

  test(
    'OTP response received after logout cannot reinstall credentials',
    () async {
      final verified = Completer<http.Response>();
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/request')) {
            return jsonResponse({'challengeId': 'challenge'});
          }
          if (request.url.path.endsWith('/verify')) return verified.future;
          return jsonResponse({});
        }),
      );
      final auth = HttpAuthRepository(api);
      await auth.requestOtp('test@example.test', channel: 'email');
      final pending = auth.verifyOtp('test@example.test', '123456');
      final assertion = expectLater(pending, throwsA(isA<ApiException>()));
      await auth.logout();
      verified.complete(
        jsonResponse({'accessToken': 'A', 'refreshToken': 'refresh-A'}),
      );
      await assertion;
      expect(api.accessToken, isNull);
    },
  );

  test('old order success and support failure cannot repopulate stores after reset', () async {
    final orderReply = Completer<List<DemoOrder>>();
    final supportReply = Completer<List<SupportTicket>>();
    final orders = OrderController(_Orders(orderReply));
    final support = SupportController(_Support(supportReply));
    final fixtures = await MockOrderRepository().fetchOrders();
    orders.orders = fixtures;
    final pendingOrders = orders.load();
    final pendingSupport = support.load();
    orders.resetAccount();
    support.resetAccount();
    expect(orders.orders, isEmpty);
    orderReply.complete(fixtures);
    supportReply.completeError(StateError('old account network error'));
    await Future.wait([pendingOrders, pendingSupport]);
    expect(orders.orders, isEmpty);
    expect(orders.state, LoadState.idle);
    expect(support.tickets, isEmpty);
    expect(support.error, isNull);
    expect(support.state, LoadState.idle);
    orders.dispose();
    support.dispose();
  });

  test(
    'late favorite rollback cannot restore the previous account favorites',
    () async {
      final repo = _Engagement();
      final catalog = CatalogController(
        MockCatalogRepository(),
        favorites: repo,
      );
      final pending = catalog.toggleFavorite('private-A');
      expect(catalog.favorites, contains('private-A'));
      catalog.resetAccount();
      repo.favorite.completeError(StateError('late error'));
      await pending;
      expect(catalog.favorites, isEmpty);
      expect(catalog.error, isNull);
      catalog.dispose();
    },
  );

  test(
    'late notification response cannot fetch counts or expose account A',
    () async {
      final repo = _Engagement();
      final engagement = EngagementController(repo);
      final pending = engagement.loadNotifications();
      engagement.resetAccount();
      repo.notifications.complete([
        AppNotification(
          id: 'A',
          type: 'order',
          title: 'Private A',
          body: 'private',
          createdAt: DateTime(2026),
          readAt: null,
        ),
      ]);
      await pending;
      expect(engagement.notifications, isEmpty);
      expect(engagement.notificationsState, LoadState.idle);
      expect(repo.countReads, 0);
      engagement.dispose();
    },
  );

  test('logout immediately resets private stores and blocks login until cleanup ends', () async {
    final auth = _Auth();
    final orders = OrderController(MockOrderRepository());
    final engagement = EngagementController(MockEngagementRepository());
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    var transitions = 0;
    var ready = 0;
    final session = SessionController(
      auth: auth,
      delivery: _Delivery(),
      onAccountChanged: () {
        transitions++;
        orders.resetAccount();
        engagement.resetAccount();
        cart.resetAccount();
      },
      onAccountReady: () async {
        ready++;
      },
    );
    session.isAuthenticated = true;
    session.user = _user('A');
    session.toggleDietPreference('private-A');
    cart.orderInstructions = 'private-A';
    engagement.loyalty = const LoyaltyAccount(points: 900, rewards: []);
    final pending = session.signOut();
    expect(session.user, isNull);
    expect(session.dietPreferences, isEmpty);
    expect(cart.orderInstructions, isEmpty);
    expect(engagement.loyalty, isNull);
    expect(transitions, 1);
    expect(await session.verifyOtp('123456'), isFalse);
    auth.logoutReply.complete();
    await pending;
    expect(await session.verifyOtp('123456'), isTrue);
    expect(session.user?.id, 'B');
    expect(transitions, 2);
    expect(ready, 1);
    session.dispose();
    orders.dispose();
    engagement.dispose();
    cart.dispose();
  });

  test('late addresses cannot restore A after logout', () async {
    final delivery = _Delivery(hold: true);
    final session = SessionController(auth: _Auth(), delivery: delivery);
    final pending = session.loadAddresses();
    session.resetAccount();
    delivery.reply.complete(await MockDeliveryRepository().fetchAddresses());
    await pending;
    expect(session.addresses, isEmpty);
    expect(session.selectedAddress, isNull);
    expect(session.addressesLoading, isFalse);
    session.dispose();
  });

  test('B loads its server cart without uploading guest or A items', () async {
    var writes = 0;
    final item = CartItem.fromBuilder(
      id: 'line-A',
      product: DemoCatalog.products().first,
      variant: null,
      modifiers: const [],
      quantity: 1,
    );
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        if (request.method == 'PUT') writes++;
        if (request.method == 'GET') {
          expect(request.headers['Authorization'], 'Bearer B');
          return jsonResponse({
            'items': [
              {...item.toJson(), 'id': 'line-B', 'quantity': 3},
            ],
          });
        }
        return jsonResponse({});
      }),
    );
    final repository = HttpCartRepository(api);
    final cart = CartController(
      cart: repository,
      pricing: MockPricingRepository(),
    );
    await cart.addItem(item);
    expect(cart.count, 1);
    cart.resetAccount();
    login(api, 'B');
    await cart.init();
    expect(cart.items.single.id, 'line-B');
    expect(cart.count, 3);
    expect(writes, 0);
    api.clearTokens();
    cart.resetAccount();
    expect(await repository.load(), isEmpty);
    cart.dispose();
  });

  test('late cart load cannot overwrite the new account cart', () async {
    final reply = Completer<List<CartItem>>();
    final cart = CartController(
      cart: _Cart(reply),
      pricing: MockPricingRepository(),
    );
    final pending = cart.init();
    cart.resetAccount();
    reply.complete([
      CartItem.fromBuilder(
        id: 'A',
        product: DemoCatalog.products().first,
        variant: null,
        modifiers: const [],
        quantity: 2,
      ),
    ]);
    await pending;
    expect(cart.items, isEmpty);
    expect(cart.loading, isFalse);
    expect(cart.loadError, isNull);
    cart.dispose();
  });
}

class _Orders extends MockOrderRepository {
  _Orders(this.reply);
  final Completer<List<DemoOrder>> reply;
  @override
  Future<List<DemoOrder>> fetchOrders() => reply.future;
}

class _Support extends MockSupportRepository {
  _Support(this.reply);
  final Completer<List<SupportTicket>> reply;
  @override
  Future<List<SupportTicket>> fetchTickets() => reply.future;
}

class _Engagement extends MockEngagementRepository {
  final favorite = Completer<void>();
  final notifications = Completer<List<AppNotification>>();
  int countReads = 0;
  @override
  Future<void> add(String id) => favorite.future;
  @override
  Future<List<AppNotification>> fetchNotifications() => notifications.future;
  @override
  Future<int> fetchUnreadNotificationCount() async {
    countReads++;
    return 1;
  }
}

class _Auth extends MockAuthRepository {
  final logoutReply = Completer<void>();
  @override
  Future<void> logout() => logoutReply.future;
  @override
  Future<bool> verifyOtp(String phone, String code) async => true;
  @override
  Future<AppUser?> fetchCurrentUser() async => _user('B');
}

AppUser _user(String id) => AppUser(
  id: id,
  fullName: id,
  phone: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _Delivery extends MockDeliveryRepository {
  _Delivery({this.hold = false});
  final bool hold;
  final reply = Completer<List<Address>>();
  @override
  Future<List<Address>> fetchAddresses() async => hold ? reply.future : [];
}

class _Cart extends MockCartRepository {
  _Cart(this.reply);
  final Completer<List<CartItem>> reply;
  @override
  Future<List<CartItem>> load() => reply.future;
}

class _Catalog extends MockCatalogRepository {
  final reply = Completer<List<Product>>();
  @override
  Future<List<Category>> fetchCategories() async => [];
  @override
  Future<List<Product>> fetchProducts({String? categoryId, String? query}) =>
      reply.future;
}

class _Pricing extends MockPricingRepository {
  final replies = <Completer<PriceQuote>>[];
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? instructions,
  }) {
    final reply = Completer<PriceQuote>();
    replies.add(reply);
    return reply.future;
  }
}
