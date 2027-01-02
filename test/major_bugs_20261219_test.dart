import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/notifications/notification_token_service.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/session/session_persistence.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/checkout/payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'corrections_ui_test.dart' as visual;
import 'fixtures/api_fixtures.dart';
import 'fixtures/demo_catalog.dart';
import 'fixtures/mock_repositories.dart';

http.Response _ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Messaging extends PushMessagingClient {
  @override
  Stream<String> get refreshes => const Stream.empty();
  @override
  Future<void> deleteToken() async {}
}

class _Quotes extends MockPricingRepository {
  int calls = 0;
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) async => PriceQuote(
    quoteId: 'quote-${++calls}',
    expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    subtotal: items.fold(0, (s, i) => s + i.lineTotal),
    deliveryFee: 0,
    serviceFee: 0,
  );
}

AppUser _user() => AppUser(
  id: 'u1',
  fullName: 'Awa Koné',
  phone: '+2250102030405',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final cache = Directory('/tmp/express-recovery-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });

  test('déconnexion : aucune lecture invité avec le jeton du compte sortant', () async {
    final calls = <http.Request>[];
    final deletion = Completer<void>();
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        calls.add(request);
        if (request.method == 'DELETE') await deletion.future;
        return _ok({'items': []});
      }),
    )..setTokens({'accessToken': 'account', 'refreshToken': 'r'});
    final cart = HttpCartRepository(api);
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
      notificationTokens: NotificationTokenService(
        api,
        messaging: _Messaging(),
      ),
    )..isAuthenticated = true;
    session.onSessionChanged = (_) => cart.resetLocal();

    final signOut = session.signOut();
    // L'interface invité est déjà là ; la révocation push est encore en cours.
    expect(session.isAuthenticated, isFalse);
    expect((await cart.loadSnapshot()).items, isEmpty);
    await cart.saveSnapshot(const []);
    expect(
      await HttpEngagementRepository(api).fetchFavoriteProductIds(),
      isEmpty,
    );
    expect(calls.where((r) => r.method != 'DELETE'), isEmpty);

    deletion.complete();
    await signOut;
    expect(calls.map((r) => '${r.method} ${r.url.path}'), [
      'DELETE /api/v1/devices/current',
      'POST /api/v1/auth/logout',
    ]);
    for (final request in calls) {
      expect(request.headers['Authorization'], 'Bearer account');
    }
    expect(api.accessToken, isNull);
    session.dispose();
  });

  test('restauration : profil indisponible → jetons hors mémoire, session stockée gardée', () async {
    FlutterSecureStorage.setMockInitialValues({
      'miadounou.express.refreshToken': 'r1',
    });
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _ok({'accessToken': 'a2', 'refreshToken': 'r2'});
        }
        return http.Response('{}', 503);
      }),
    );
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
      persistence: StoredSession(api),
    );
    await session.restore();
    await Future<void>.delayed(Duration.zero);

    expect(session.isAuthenticated, isFalse);
    expect(api.accessToken, isNull);
    expect(api.refreshToken, isNull);
    expect(
      await const FlutterSecureStorage().read(
        key: 'miadounou.express.refreshToken',
      ),
      'r2',
    );
    session.dispose();
  });

  testWidgets(
    'session restaurée pendant l’écran de connexion → on quitte /connexion',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final router = AppRouter.createRouter(
        initialLocation: AppRoutes.login,
        session: session,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => CatalogController(MockCatalogRepository())
                ..categories = DemoCatalog.categories
                ..products = DemoCatalog.products()
                ..state = LoadState.ready,
            ),
            ChangeNotifierProvider(
              create: (_) => CartController(
                cart: MockCartRepository(),
                pricing: MockPricingRepository(),
              ),
            ),
            ChangeNotifierProvider.value(value: session),
            ChangeNotifierProvider(
              create: (_) => OrderController(MockOrderRepository()),
            ),
            ChangeNotifierProvider(
              create: (_) => EngagementController(MockEngagementRepository()),
            ),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, '/connexion');

      session
        ..user = _user()
        ..isAuthenticated = true
        ..notifyListeners();
      await tester.pumpAndSettle();
      expect(router.routerDelegate.currentConfiguration.uri.path, '/accueil');
    },
  );

  test(
    'les refus anglais de création de commande sont affichés en français',
    () {
      String shown(String message, [int status = 409]) => apiErrorMessage(
        ApiException(
          message,
          statusCode: status,
          code: status == 409 ? 'CONFLICT' : 'VALIDATION_ERROR',
        ),
      );
      for (final message in [
        'Insufficient stock',
        'Stock changed; retry checkout',
        'Insufficient ingredient stock',
        'Ingredient stock changed',
        'Kitchen at capacity',
        'Kitchen or zone unavailable',
        'Product is not served by this kitchen',
        'Scheduling requirements changed; request a new quote',
        'Recipe changed; request a new quote',
        'Recipe status unavailable',
        'Recipe kitchen unavailable',
        'Coupon no longer valid',
        'Coupon changed',
        'Quote used or expired',
      ]) {
        expect(shown(message), isNot(message), reason: message);
      }
      expect(
        shown('Kitchen at capacity'),
        startsWith('La cuisine est complète'),
      );
      expect(
        shown('Payment method wave is not configured', 400),
        startsWith('Ce moyen de paiement'),
      );
      // Un refus déjà rédigé pour le client reste tel quel.
      expect(shown('Stock insuffisant.'), 'Stock insuffisant.');
    },
  );

  for (final (status, code, message, shown) in const [
    (
      409,
      'CONFLICT',
      'Insufficient stock',
      'n’est plus disponible en quantité suffisante',
    ),
    (
      400,
      'SLOT_TOO_SOON',
      'Requested time must allow 30 minutes',
      'Ce créneau est trop proche',
    ),
  ]) {
    testWidgets(
      'refus $code à la création : libellé français et nouveau devis, pas de boucle',
      (tester) async {
        visual.viewport(tester, 390);
        final creations = <http.Request>[];
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient((r) async {
            if (r.url.path.endsWith('/payment-options')) {
              return _ok({'provider': 'mock', 'mode': 'simulation'});
            }
            if (r.url.path.endsWith('/orders') && r.method == 'POST') {
              creations.add(r);
              return http.Response(
                jsonEncode({
                  'error': {'code': code, 'message': message},
                }),
                status,
                headers: {'content-type': 'application/json'},
              );
            }
            return _ok({'items': []});
          }),
        )..accessToken = 'token';
        final repo = HttpOrderRepository(api);
        final orders = OrderController(repo);
        final memory = MockCartRepository();
        await memory.save([
          CartItem(
            id: 'line',
            productId: 'product',
            productName: 'Repas',
            imageAsset: '',
            unitBasePrice: 1500,
            quantity: 1,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ]);
        final quotes = _Quotes();
        final cart = CartController(cart: memory, pricing: quotes);
        await cart.init();
        final session =
            SessionController(
                auth: MockAuthRepository(),
                delivery: MockDeliveryRepository(),
              )
              ..isAuthenticated = true
              ..selectedAddress = Address(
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
        final router = GoRouter(
          initialLocation: '/paiement',
          routes: [
            GoRoute(path: '/paiement', builder: (_, _) => const PaymentPage()),
          ],
        );
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repo),
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: session),
            ],
            child: MaterialApp.router(theme: lightTheme, routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        final quotesBefore = quotes.calls;
        await tester.tap(find.text('Carte bancaire'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pay-submit')));
        await tester.pumpAndSettle();

        expect(creations.length, 1);
        expect(quotes.calls, quotesBefore + 1);
        expect(find.textContaining(message), findsNothing);
        expect(find.textContaining(shown), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('pay-submit')));
        await tester.tap(find.byKey(const ValueKey('pay-submit')));
        await tester.pumpAndSettle();
        expect(creations.length, 2);
        expect(
          jsonDecode(creations[1].body)['quoteId'],
          isNot(jsonDecode(creations[0].body)['quoteId']),
        );
        await tester.pumpWidget(const SizedBox());
        router.dispose();
        cart.dispose();
        session.dispose();
        orders.dispose();
      },
    );
  }
}
