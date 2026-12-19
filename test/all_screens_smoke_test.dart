import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'fixtures/unavailable_maps_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/repositories/reviews_repository.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;
import 'fixtures/demo_catalog.dart';
import 'fixtures/mock_repositories.dart';

/// Every route of the app opens its screen, signed in, on phones (320 to
/// 430 px, text up to x1.3); tablet, landscape and text x2.0 cover a dozen
/// representative routes (purchase path, account, support): no exception,
/// no overflow, no "page
/// introuvable", no unexpected redirect, no control under 48 dp or
/// without an accessible name. Test data only (fixtures).
void main() {
  setUpAll(() => visual.fonts(force: true));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // (route, path expected after redirects)
  const order = 'DEMO-4821';
  final routes = <(String, String)>[
    (AppRoutes.onboarding, AppRoutes.onboarding),
    (AppRoutes.language, AppRoutes.language),
    (AppRoutes.zone, AppRoutes.zone),
    // Signed in (as here), the login screen redirects to the return location.
    (AppRoutes.login, AppRoutes.home),
    (AppRoutes.signup, AppRoutes.signup),
    (AppRoutes.home, AppRoutes.home),
    (AppRoutes.explore, AppRoutes.explore),
    (AppRoutes.catalog, AppRoutes.catalog),
    (AppRoutes.search, AppRoutes.search),
    (
      '${AppRoutes.product}/p_bowl_signature',
      '${AppRoutes.product}/p_bowl_signature',
    ),
    (
      '${AppRoutes.builder}/p_bowl_signature',
      '${AppRoutes.builder}/p_bowl_signature',
    ),
    (AppRoutes.cakeBuilder, AppRoutes.cakeBuilder),
    (AppRoutes.cart, AppRoutes.cart),
    (AppRoutes.addresses, AppRoutes.addresses),
    (AppRoutes.addressEdit, AppRoutes.addressEdit),
    (AppRoutes.zoneUnavailable, AppRoutes.zoneUnavailable),
    (AppRoutes.checkout, AppRoutes.checkout),
    ('${AppRoutes.payment}/$order', '${AppRoutes.payment}/$order'),
    ('${AppRoutes.legacyPayment}/$order', '${AppRoutes.payment}/$order'),
    (
      '${AppRoutes.orderConfirmed}/$order',
      '${AppRoutes.orderConfirmed}/$order',
    ),
    ('${AppRoutes.tracking}/$order', '${AppRoutes.tracking}/$order'),
    (AppRoutes.orders, AppRoutes.orders),
    ('${AppRoutes.orderDetail}/$order', '${AppRoutes.orderDetail}/$order'),
    (AppRoutes.reorder, AppRoutes.reorder),
    (AppRoutes.account, AppRoutes.account),
    (AppRoutes.profile, AppRoutes.profile),
    ('${AppRoutes.contactChange}?canal=email', AppRoutes.contactChange),
    (AppRoutes.favorites, AppRoutes.favorites),
    (AppRoutes.rewards, AppRoutes.rewards),
    (AppRoutes.coupons, AppRoutes.coupons),
    (AppRoutes.reviews, AppRoutes.reviews),
    (AppRoutes.helpCenter, AppRoutes.helpCenter),
    (AppRoutes.claim, AppRoutes.claim),
    ('${AppRoutes.ticket}/TCK-2201', '${AppRoutes.ticket}/TCK-2201'),
    (AppRoutes.notifications, AppRoutes.notifications),
    (AppRoutes.privacy, AppRoutes.privacy),
    (AppRoutes.sessions, AppRoutes.sessions),
    (AppRoutes.settings, AppRoutes.settings),
    (AppRoutes.aiAssistant, AppRoutes.aiAssistant),
  ];

  // Tablet, landscape and text x2.0: purchase path, account and support.
  final representative = <String>{
    AppRoutes.home,
    AppRoutes.catalog,
    '${AppRoutes.product}/p_bowl_signature',
    '${AppRoutes.builder}/p_bowl_signature',
    AppRoutes.cart,
    AppRoutes.checkout,
    '${AppRoutes.payment}/$order',
    '${AppRoutes.tracking}/$order',
    AppRoutes.account,
    AppRoutes.helpCenter,
  };

  // Canary: the harness really detects an overflow.
  testWidgets('canary: an overflowing widget is detected', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Row(children: [SizedBox(width: 600, height: 10)])),
      ),
    );
    expect(tester.takeException(), isNotNull);
  });

  for (final (size, scale) in [
    (const Size(390, 844), 1.0),
    (const Size(320, 640), 1.3),
    (const Size(375, 667), 1.0),
    (const Size(430, 932), 1.0),
    (const Size(768, 1024), 1.0),
    (const Size(844, 390), 1.0),
    (const Size(390, 844), 2.0),
  ]) {
    final extreme = size.width > 430 || scale > 1.3;
    for (final (route, expected) in routes) {
      if (extreme && !representative.contains(expected)) continue;
      testWidgets('$route opens (${size.width.toInt()} px, x$scale)', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final auth = MockAuthRepository();
        final engagement = MockEngagementRepository();
        final orderRepository = MockOrderRepository();
        final session = SessionController(
          auth: auth,
          delivery: MockDeliveryRepository(),
        )..onboardingDone = true;
        final orders = OrderController(orderRepository);
        final support = SupportController(MockSupportRepository());
        await tester.runAsync(() async {
          await session.loadZones();
          session
            ..user = await auth.fetchCurrentUser()
            ..isAuthenticated = true;
          await session.loadAddresses();
          await orders.load();
          await support.load();
        });
        // No server: the few screens that call the API directly show their
        // error state, which must render too.
        final api = HttpApiClient(baseUrl: 'http://127.0.0.1:9');
        final router = AppRouter.createRouter(
          initialLocation: route,
          session: session,
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<HttpApiClient>.value(value: api),
              Provider(create: (_) => ReviewsRepository(api)),
              Provider<MapsRepository>.value(
                value: UnavailableMapsRepository(),
              ),
              Provider<AuthRepository>.value(value: auth),
              Provider<OrderRepository>.value(value: orderRepository),
              Provider<FavoritesRepository>.value(value: engagement),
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
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider.value(value: support),
              ChangeNotifierProvider(
                create: (_) => EngagementController(engagement),
              ),
            ],
            child: MaterialApp.router(theme: lightTheme, routerConfig: router),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(tester.takeException(), isNull);
        expect(find.text('Page introuvable'), findsNothing);
        expect(router.routerDelegate.currentConfiguration.uri.path, expected);
        expect(find.byType(Scaffold), findsWidgets);
        // Accessibility: every control is at least 48 dp and has a name.
        final semantics = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          semantics.dispose();
        }

        await tester.pumpWidget(const SizedBox());
        // Flush the screens' timers (resend delay, polling).
        await tester.pump(const Duration(seconds: 70));
      });
    }
  }
}
