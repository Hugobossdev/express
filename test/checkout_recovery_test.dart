import 'fixtures/api_fixtures.dart';

import 'package:miadounou/features/orders/orders_page.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/features/checkout/checkout_page.dart';
import 'package:miadounou/features/home/home_page.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:flutter/services.dart';

import 'fixtures/demo_catalog.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/features/checkout/payment_page.dart';
import 'package:miadounou/features/support/support_pages.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/catalog/product_detail_page.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;

http.Response ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
CartItem item([String id = 'line']) => CartItem(
  id: id,
  productId: 'product',
  productName: 'Repas',
  imageAsset: '',
  unitBasePrice: 1500,
  quantity: 1,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);
Address address() => Address(
  id: 'address',
  userId: 'user',
  label: 'Maison',
  line1: 'Rue test',
  district: 'Quartier',
  city: 'Ville',
  zoneId: 'zone',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

class Quotes extends MockPricingRepository {
  int calls = 0;
  bool fail = false;
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) async {
    if (fail) throw const ApiException('Devis indisponible.');
    return PriceQuote(
      quoteId: 'quote-${++calls}',
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      subtotal: items.fold(0, (s, i) => s + i.lineTotal),
      deliveryFee: 0,
      serviceFee: 0,
    );
  }
}

Map<String, dynamic> orderJson({String status = 'PENDING'}) => {
  'id': 'order-1',
  'status': status == 'SUCCEEDED' ? 'CONFIRMED' : 'CREATED',
  'paymentMethod': 'mock',
  'paymentStatus': status,
  'subtotal': 1500,
  'deliveryFee': 0,
  'serviceFee': 0,
  'discount': 0,
};
Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!visual.captureEnabled) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File('docs/testing/evidence/recovery-20261101/$name.png');
    await f.parent.create(recursive: true);
    await f.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-recovery-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  test('R1 guest favorite 401 preserves guest cart and does not expire an absent identity', () async {
    final requests = <http.Request>[];
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        requests.add(r);
        return http.Response('{}', 401);
      }),
    );
    final cart = HttpCartRepository(api);
    await cart.saveSnapshot([item()]);
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    session.onSessionChanged = (authenticated) {
      if (!authenticated) cart.resetLocal();
    };
    api.onSessionExpired = session.expireSession;
    final catalog = CatalogController(
      MockCatalogRepository(),
      favorites: HttpEngagementRepository(api),
    );
    await catalog.toggleFavorite('product');
    expect(requests.single.headers['Authorization'], isNull);
    expect(session.revision, 0);
    expect((await cart.load()).single.id, 'line');
    expect(session.authError, isNull);
    expect(catalog.isFavorite('product'), false);
    catalog.dispose();
    session.dispose();
  });
  test('R1 guest customization denial preserves identity, authenticated denial expires it', () async {
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async => http.Response('{}', 401)),
    );
    var expirations = 0;
    api.onSessionExpired = () => expirations++;
    await expectLater(
      HttpPricingRepository(api).validateCustomization(item()),
      throwsA(isA<ApiException>()),
    );
    expect(expirations, 0);
    api.accessToken = 'expired';
    await expectLater(
      HttpPricingRepository(api).validateCustomization(item()),
      throwsA(isA<ApiException>()),
    );
    expect(expirations, 1);
  });
  test('R3 available discovery never fabricates popularity, novelty or bestseller evidence', () async {
    final response = await File('test/fixtures/express-reaudit-catalog.json')
        .readAsString();
    final repo = HttpCatalogRepository(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient(
        (r) async => http.Response(
          encodeApiFixture(jsonDecode(response)),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );
    final catalog = CatalogController(repo);
    catalog.products = await repo.fetchProducts();
    expect(catalog.products.length, 16);
    expect(catalog.popular, isEmpty);
    expect(catalog.novelties, isEmpty);
    expect(catalog.bestSellers, isEmpty);
    expect(catalog.discover.every((p) => p.available), true);
    expect(catalog.recommended.every((p) => p.available), true);
    expect(catalog.products.where((p) => !p.available), isNotEmpty);
    catalog.dispose();
  });
  test('typed simulation and same-outcome retries preserve key, body and server amount', () async {
    final writes = <http.Request>[];
    var failures = 1;
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/simulate')) {
          writes.add(r);
          if (failures-- > 0) return http.Response('{}', 503);
          return ok({'received': true});
        }
        return http.Response('{}', 404);
      }),
    )..accessToken = 'token';
    final repo = HttpOrderRepository(api);
    const intentId = 'intent-1';
    await expectLater(
      repo.simulatePayment(intentId, 'SUCCEEDED'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      repo.simulatePayment(intentId, 'FAILED'),
      throwsA(isA<ApiException>()),
    );
    await repo.simulatePayment(intentId, 'SUCCEEDED');
    expect(writes.length, 2);
    expect(writes[0].body, writes[1].body);
    expect(jsonDecode(writes[0].body), {'outcome': 'SUCCEEDED'});
    expect(
      writes[0].headers['Idempotency-Key'],
      writes[1].headers['Idempotency-Key'],
    );
    repo.resetLocal();
    expect(repo.creationAttempt, isNull);
  });
  test('definitive creation rejection allows a new quote; uncertainty blocks new creation', () async {
    final writes = <http.Request>[];
    var status = 409;
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/payment-options')) {
          return ok({'provider': 'mock', 'mode': 'simulation'});
        }
        if (r.method == 'GET') return ok(orderJson());
        writes.add(r);
        return http.Response('{}', status);
      }),
    )..accessToken = 'token';
    final repo = HttpOrderRepository(api);
    final draft = (await repo.fetchOrder('draft'))!;
    await expectLater(
      repo.createOrder(draft, quoteId: 'quote-1'),
      throwsA(isA<ApiException>()),
    );
    expect(repo.creationAttempt, isNull);
    status = 503;
    await expectLater(
      repo.createOrder(draft, quoteId: 'quote-2', instructions: 'Original'),
      throwsA(isA<ApiException>()),
    );
    await expectLater(
      repo.createOrder(draft, quoteId: 'quote-3', instructions: 'Modified'),
      throwsA(isA<ApiException>()),
    );
    expect(writes.length, 2);
    await expectLater(repo.retryOrderCreation(), throwsA(isA<ApiException>()));
    expect(writes[1].body, writes[2].body);
    expect(
      writes[1].headers['Idempotency-Key'],
      writes[2].headers['Idempotency-Key'],
    );
    repo.resetLocal();
    expect(repo.creationAttempt, isNull);
  });
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets(
      'R2 uncertain creation survives navigation and quote expiry, then simulation confirms at $width',
      (tester) async {
        visual.viewport(tester, width);
        final writes = <http.Request>[];
        var paymentStatus = 'PENDING';
        var intents = 0, simulations = 0;
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/payment-options')) {
              return ok({'provider': 'mock', 'mode': 'simulation'});
            }
            if (r.url.path.endsWith('/orders') && r.method == 'POST') {
              writes.add(r);
              return writes.length == 1
                  ? http.Response('{}', 503)
                  : ok(orderJson());
            }
            if (r.url.path.endsWith('/payment-intents')) {
              intents++;
              expect(jsonDecode(r.body), {
                'orderId': 'order-1',
                'channel': 'card',
              });
              return ok({
                'id': 'intent-1',
                'orderId': 'order-1',
                'provider': 'mock',
                'mock': true,
                'channel': 'card',
                'status': 'PROCESSING',
                'amount': 1500,
                'currency': 'XOF',
                'nextAction': {'type': 'simulation'},
              });
            }
            if (r.url.path.endsWith('/simulate')) {
              simulations++;
              expect(jsonDecode(r.body), {'outcome': 'SUCCEEDED'});
              paymentStatus = 'SUCCEEDED';
              return ok({'received': true});
            }
            if (r.url.path.endsWith('/orders')) return ok({'items': []});
            return ok(orderJson(status: paymentStatus));
          }),
        )..accessToken = 'token';
        final repo = HttpOrderRepository(api);
        final orders = OrderController(repo);
        final memory = MockCartRepository();
        await memory.save([item()]);
        final quotes = Quotes();
        final cart = CartController(cart: memory, pricing: quotes);
        await cart.init();
        final session =
            SessionController(
                auth: MockAuthRepository(),
                delivery: MockDeliveryRepository(),
              )
              ..isAuthenticated = true
              ..selectedAddress = address();
        final router = GoRouter(
          initialLocation: '/paiement',
          routes: [
            GoRoute(
              path: '/paiement',
              builder: (_, s) =>
                  PaymentPage(orderId: s.uri.queryParameters['commande']),
            ),
            GoRoute(path: '/panier', builder: (_, s) => const CartPage()),
            GoRoute(path: '/checkout', builder: (_, s) => const CheckoutPage()),
            GoRoute(
              path: '/commande-confirmee/:id',
              builder: (_, s) =>
                  const Scaffold(body: Text('Statut serveur confirmé')),
            ),
          ],
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repo),
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: session),
              ChangeNotifierProvider(
                create: (_) =>
                    CatalogController(MockCatalogRepository())
                      ..state = LoadState.ready,
              ),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                routerConfig: router,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Paiement simulé, aucun débit'), findsOneWidget);
        await capture(tester, key, 'simulation-checkout-${width.toInt()}');
        await tester.tap(find.text('Carte bancaire'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay-submit')));
        await tester.pumpAndSettle();
        expect(writes.length, 1);
        expect(intents, 0);
        await capture(tester, key, 'creation-uncertain-${width.toInt()}');
        await tester.tap(find.text('Retour au panier'));
        await tester.pumpAndSettle();
        await cart.addItem(item('added-later'));
        expect(cart.items.single.quantity, 2);
        quotes.fail = true;
        await tester.pump(const Duration(minutes: 11));
        await cart.refreshQuote();
        expect(cart.readyToPay, false);
        expect(cart.quoteError, isNotNull);
        await tester.pumpAndSettle();
        await capture(tester, key, 'cart-recovery-${width.toInt()}');
        await tester.tap(find.text('Commander'));
        await tester.pumpAndSettle();
        await capture(tester, key, 'checkout-recovery-${width.toInt()}');
        expect(find.text('Vérifier la création'), findsOneWidget);
        await tester.tap(find.text('Vérifier la création'));
        await tester.pumpAndSettle();
        expect(writes.length, 1);
        await tester.tap(find.text('Vérifier la création'));
        await tester.pumpAndSettle();
        expect(writes.length, 2);
        expect(writes[0].body, writes[1].body);
        expect(
          writes[0].headers['Idempotency-Key'],
          writes[1].headers['Idempotency-Key'],
        );
        expect(
          router.routeInformationProvider.value.uri.queryParameters['commande'],
          'order-1',
        );
        // Same plate added meanwhile: one line of two, of which the order takes one.
        expect(cart.items.map((i) => (i.id, i.quantity)), [('line', 1)]);
        expect(repo.creationAttempt, isNull);
        expect(intents, 0);
        await tester.tap(find.text('Carte bancaire'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay-submit')));
        await tester.pumpAndSettle();
        expect(intents, 1);
        await capture(tester, key, 'simulation-choice-${width.toInt()}');
        final semantics = tester.ensureSemantics();
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
        await tester.tap(find.text('Simuler un succès'));
        await tester.pumpAndSettle();
        expect(intents, 1);
        expect(simulations, 1);
        expect(writes.length, 2);
        expect(orders.byId('order-1')!.paymentStatus, PaymentStatus.paid);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        router.dispose();
        cart.dispose();
        session.dispose();
        orders.dispose();
      },
    );
  }
  testWidgets('guest FAQ makes no private ticket request', (tester) async {
    var calls = 0;
    final api = HttpApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((r) async {
        // The public contact read is allowed; only private requests count.
        if (!r.url.path.endsWith('/catalog/business')) calls++;
        return http.Response('{}', 401);
      }),
    );
    final support = SupportController(HttpSupportRepository(api));
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: support),
          ChangeNotifierProvider.value(value: session),
        ],
        child: const MaterialApp(home: HelpCenterPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Questions fréquentes'), findsOneWidget);
    expect(
      find.text('Se connecter pour voir mes réclamations'),
      findsOneWidget,
    );
    expect(calls, 0);
    await tester.pumpWidget(const SizedBox());
    support.dispose();
    session.dispose();
  });
  testWidgets(
    'guest favorite routes to login and returns to product without changing cart',
    (tester) async {
      final catalog = CatalogController(MockCatalogRepository());
      catalog.products = DemoCatalog.products();
      catalog.state = LoadState.ready;
      final product = catalog.products.first;
      final memory = MockCartRepository();
      await memory.save([item()]);
      final cart = CartController(cart: memory, pricing: Quotes());
      await cart.init();
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final router = GoRouter(
        initialLocation: '/produit/${product.id}',
        routes: [
          GoRoute(
            path: '/produit/:id',
            builder: (_, s) =>
                ProductDetailPage(productId: s.pathParameters['id']!),
          ),
          GoRoute(
            path: '/connexion',
            builder: (_, s) => const Scaffold(body: Text('Connexion')),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: session),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(find.text('Connexion'), findsOneWidget);
      expect(session.returnLocation, '/produit/${product.id}');
      expect(cart.items.length, 1);
      expect(catalog.favorites, isEmpty);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      catalog.dispose();
      cart.dispose();
      session.dispose();
    },
  );
  testWidgets(
    'guest Food Builder composes locally without protected validation',
    (tester) async {
      var calls = 0;
      final api = HttpApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async {
          calls++;
          return http.Response('{}', 401);
        }),
      );
      final catalog = CatalogController(MockCatalogRepository());
      catalog.products = DemoCatalog.products();
      catalog.state = LoadState.ready;
      final product = catalog.products.firstWhere((p) => p.configurable);
      final cart = CartController(
        cart: HttpCartRepository(api),
        pricing: HttpPricingRepository(api),
      );
      // Le panier invité lit le stockage local : vrai asynchrone hors horloge simulée.
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(cart.init);
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final router = GoRouter(
        initialLocation: '/builder',
        routes: [
          GoRoute(
            path: '/builder',
            builder: (_, s) => FoodBuilderPage(productId: product.id),
          ),
          GoRoute(
            path: '/panier',
            builder: (_, s) => const Scaffold(body: Text('Panier invité')),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<PricingRepository>.value(
              value: HttpPricingRepository(api),
            ),
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: session),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final builder = Provider.of<FoodBuilderController>(
        tester.element(find.text(product.name).first),
        listen: false,
      );
      for (final group in product.modifierGroups) {
        for (final option
            in group.options.where((o) => o.available).take(group.min)) {
          if (!builder.isSelected(group.id, option.id)) {
            builder.toggle(group, option);
          }
        }
      }
      expect(builder.isComplete, true);
      while (!builder.isLastStep) {
        builder.next();
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter au panier'));
      await tester.pumpAndSettle();
      expect(cart.items.length, 1);
      expect(calls, 0);
      expect(session.revision, 0);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      catalog.dispose();
      cart.dispose();
      session.dispose();
    },
  );
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets(
      'unavailable checkout blocks creation and retries capabilities at $width',
      (tester) async {
        visual.viewport(tester, width);
        var fail = true, creates = 0;
        final api = HttpApiClient(
          baseUrl: 'https://example.test',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/payment-options')) {
              return fail
                  ? http.Response('{}', 503)
                  : ok({'provider': 'mock', 'mode': 'simulation'});
            }
            if (r.method == 'POST') creates++;
            return ok({});
          }),
        )..accessToken = 'token';
        final repo = HttpOrderRepository(api),
            orders = OrderController(HttpOrderRepository(api));
        final memory = MockCartRepository();
        await memory.save([item()]);
        final cart = CartController(cart: memory, pricing: Quotes());
        await cart.init();
        final session =
            SessionController(
                auth: MockAuthRepository(),
                delivery: MockDeliveryRepository(),
              )
              ..isAuthenticated = true
              ..selectedAddress = address();
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repo),
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: session),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const PaymentPage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ElevatedButton>(find.byKey(const ValueKey('pay-submit')))
              .onPressed,
          isNull,
        );
        expect(creates, 0);
        await capture(tester, key, 'payment-unavailable-${width.toInt()}');
        fail = false;
        await tester.tap(find.text('Actualiser'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Carte bancaire'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<ElevatedButton>(find.byKey(const ValueKey('pay-submit')))
              .onPressed,
          isNotNull,
        );
        expect(creates, 0);
        await tester.pumpWidget(const SizedBox());
        cart.dispose();
        orders.dispose();
        session.dispose();
      },
    );
    testWidgets(
      'home keeps unavailable catalog and explains empty discovery at $width',
      (tester) async {
        visual.viewport(tester, width);
        final response = File('test/fixtures/express-reaudit-catalog.json')
            .readAsStringSync();
        final json = jsonDecode(response) as Map<String, dynamic>;
        for (final p in json['data'] as List) {
          p['available'] = false;
        }
        final repo = HttpCatalogRepository(
          baseUrl: 'https://example.test',
          client: MockClient((r) async => ok(json['data'])),
        );
        final catalog = CatalogController(repo)
          ..products = await repo.fetchProducts()
          ..state = LoadState.ready;
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: Quotes(),
        );
        final session = SessionController(
          auth: MockAuthRepository(),
          delivery: MockDeliveryRepository(),
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: catalog),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: session),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const HomePage(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Aucun plat disponible pour le moment'),
          findsOneWidget,
        );
        expect(find.text('Populaires cette semaine'), findsNothing);
        expect(find.text('Nouveautés'), findsNothing);
        expect(catalog.products.length, 16);
        await capture(tester, key, 'home-unavailable-${width.toInt()}');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        catalog.dispose();
        cart.dispose();
        session.dispose();
      },
    );
  }
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets('order summary identifies a simulated payment at $width', (
      tester,
    ) async {
      visual.viewport(tester, width);
      final api = HttpApiClient(
        baseUrl: 'https://example.test',
        client: MockClient((r) async => ok(orderJson(status: 'SUCCEEDED'))),
      )..accessToken = 'token';
      final repo = HttpOrderRepository(api),
          orders = OrderController(HttpOrderRepository(api));
      final order = (await repo.fetchOrder('order-1'))!;
      final key = GlobalKey();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: orders,
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: lightTheme,
              home: Scaffold(
                body: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: OrderCard(order: order),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Paiement simulé, aucun débit'), findsOneWidget);
      await capture(tester, key, 'simulated-order-${width.toInt()}');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      orders.dispose();
    });
  }
}
