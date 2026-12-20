import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'fixtures/unavailable_maps_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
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

/// Opt-in design evidence for the 10 November 2026 redesign:
/// `flutter test test/redesign_capture_test.dart
/// --dart-define=CAPTURE_REDESIGN=true`. Demo catalogue only.
const _enabled = bool.fromEnvironment('CAPTURE_REDESIGN');
const _dir = String.fromEnvironment(
  'CAPTURE_DIR',
  defaultValue: 'docs/testing/evidence/express-redesign-20261110',
);

/// A screen to capture: where it opens, then the moments to shoot, each
/// after pumping the given time (ms).
class _Shot {
  const _Shot(
    this.route,
    this.frames, {
    this.size = const Size(390, 844),
    this.cartLines = 0,
    this.account = false,
    this.signedIn = false,
    this.taps = const [],
    this.noOrders = false,
  });
  final String route;
  final List<(String name, int afterMs)> frames;
  final Size size;

  /// Demo dishes put in the cart before the screen opens.
  final int cartLines;

  /// Loads the demo zones, addresses and orders before the screen opens.
  final bool account;

  /// Opens the screen as the demo customer instead of a guest.
  final bool signedIn;

  /// Labels tapped in turn once the screen is up, before the frames are shot.
  final List<String> taps;

  /// Opens the screen with an account that has no order yet.
  final bool noOrders;
}

/// Demo payment methods (simulation mode): the mock repository offers none.
class _NoOrders extends _DemoPayments {
  @override
  Future<List<CustomerOrder>> fetchOrders() async => const [];
}

class _DemoPayments extends MockOrderRepository {
  /// The demo order in progress carries no server status: give it the one
  /// the Core API would send, so the tracking screens show a real stage.
  CustomerOrder _withServerStatus(CustomerOrder o) => o.isTerminated
      ? o
      : CustomerOrder(
          orderStatus: OrderStatus.confirmed,
          customerStatus: 'preparing',
          id: o.id,
          userId: o.userId,
          items: o.items,
          address: o.address,
          subtotal: o.subtotal,
          deliveryFee: o.deliveryFee,
          serviceFee: o.serviceFee,
          discount: o.discount,
          paymentMethodLabel: o.paymentMethodLabel,
          paymentStatus: o.paymentStatus,
          productionStatus: o.productionStatus,
          deliveryStatus: o.deliveryStatus,
          createdAt: o.createdAt,
          updatedAt: o.updatedAt,
        );

  @override
  Future<List<CustomerOrder>> fetchOrders() async =>
      (await super.fetchOrders()).map(_withServerStatus).toList();

  @override
  Future<CustomerOrder?> fetchOrder(String orderId) async {
    final order = await super.fetchOrder(orderId);
    return order == null ? null : _withServerStatus(order);
  }

  @override
  Future<PaymentOptions> fetchPaymentOptions() async => const PaymentOptions(
    provider: 'mock',
    mode: PaymentMode.simulation,
    cashOnDelivery: true,
    channels: [
      PaymentChannel(
        id: 'orange-money-ci',
        label: 'Orange Money',
        flow: PaymentFlow.otp,
        requiresPhone: true,
        ussd: '#144*82#',
      ),
      PaymentChannel(
        id: 'mtn-ci',
        label: 'MTN MoMo',
        flow: PaymentFlow.push,
        requiresPhone: true,
      ),
      PaymentChannel(
        id: 'wave-ci',
        label: 'Wave',
        flow: PaymentFlow.redirect,
        requiresPhone: true,
      ),
      PaymentChannel(
        id: 'card',
        label: 'Carte bancaire',
        flow: PaymentFlow.redirect,
        requiresPhone: false,
      ),
    ],
  );
}

const _shots = <_Shot>[
  _Shot(AppRoutes.splash, [
    ('splash-1-plate', 320),
    ('splash-2-rim', 420),
    ('splash-3-settled', 600),
  ]),
  _Shot(AppRoutes.onboarding, [('onboarding', 1200)]),
  _Shot(AppRoutes.home, [('home-entrance', 220), ('home', 1300)]),
  _Shot(AppRoutes.explore, [('explore', 1500)]),
  _Shot(AppRoutes.catalog, [('catalog', 1500)]),
  _Shot('${AppRoutes.catalog}?categorie=cat_grill&titre=Grillades', [
    ('catalog-category', 1500),
  ]),
  _Shot(AppRoutes.home, [('home-320', 1500)], size: Size(320, 640)),
  _Shot(AppRoutes.catalog, [('catalog-320', 1500)], size: Size(320, 640)),
  _Shot(AppRoutes.home, [('home-768', 1500)], size: Size(768, 1024)),
  _Shot('${AppRoutes.product}/p_frites', [('product-classic', 1500)]),
  _Shot('${AppRoutes.product}/p_bowl_signature', [
    ('product-configurable', 1500),
  ]),
  _Shot('${AppRoutes.product}/p_frites', [
    ('product-classic-320', 1500),
  ], size: Size(320, 640)),
  _Shot(AppRoutes.cart, [('cart', 1500)], cartLines: 2),
  _Shot(
    AppRoutes.cart,
    [('cart-full', 1500)],
    size: Size(390, 1500),
    cartLines: 2,
  ),
  _Shot('${AppRoutes.product}/p_frites', [
    ('product-classic-full', 1500),
  ], size: Size(390, 1500)),
  _Shot(
    AppRoutes.cart,
    [('cart-320', 1500)],
    size: Size(320, 640),
    cartLines: 2,
  ),
  _Shot(AppRoutes.checkout, [('checkout', 1500)], cartLines: 2, account: true),
  _Shot(
    AppRoutes.checkout,
    [('checkout-full', 1500)],
    size: Size(390, 1400),
    cartLines: 2,
    account: true,
  ),
  _Shot(
    AppRoutes.checkout,
    [('checkout-320', 1500)],
    size: Size(320, 640),
    cartLines: 2,
    account: true,
  ),
  _Shot(AppRoutes.payment, [('payment', 1500)], cartLines: 2, account: true),
  _Shot(
    AppRoutes.payment,
    [('payment-method-full', 1500)],
    size: Size(390, 1300),
    cartLines: 2,
    account: true,
    taps: ['Orange Money'],
  ),
  _Shot(
    AppRoutes.payment,
    [('payment-method-320', 1500)],
    size: Size(320, 640),
    cartLines: 2,
    account: true,
    taps: ['MTN MoMo'],
  ),
  _Shot(AppRoutes.home, [('home-active-order', 1500)], account: true),
  _Shot(AppRoutes.orders, [('orders', 1500)], account: true),
  _Shot(
    AppRoutes.orders,
    [('orders-history', 1500)],
    account: true,
    taps: ['Historique'],
  ),
  _Shot(
    AppRoutes.orders,
    [('orders-320', 1500)],
    size: Size(320, 640),
    account: true,
  ),
  _Shot('${AppRoutes.tracking}/DEMO-4821', [('tracking', 1500)], account: true),
  _Shot(
    '${AppRoutes.tracking}/DEMO-4821',
    [('tracking-full', 1500)],
    size: Size(390, 2000),
    account: true,
  ),
  _Shot(
    '${AppRoutes.tracking}/DEMO-4821',
    [('tracking-320', 1500)],
    size: Size(320, 640),
    account: true,
  ),
  _Shot(
    '${AppRoutes.orderDetail}/DEMO-4712',
    [('order-detail-full', 1500)],
    size: Size(390, 1300),
    account: true,
  ),
  _Shot('${AppRoutes.orderConfirmed}/DEMO-4821', [
    ('order-confirmed', 1500),
  ], account: true),
  _Shot(AppRoutes.account, [('account-guest', 1500)]),
  _Shot(AppRoutes.account, [('account', 1500)], account: true, signedIn: true),
  _Shot(
    AppRoutes.account,
    [('account-full', 1500)],
    size: Size(390, 1750),
    account: true,
    signedIn: true,
  ),
  _Shot(
    AppRoutes.account,
    [('account-320', 1500)],
    size: Size(320, 640),
    account: true,
    signedIn: true,
  ),
  _Shot(
    AppRoutes.settings,
    [('settings', 1500)],
    account: true,
    signedIn: true,
  ),
  _Shot('${AppRoutes.builder}/p_bowl_signature', [('builder-step1', 1500)]),
  _Shot(
    '${AppRoutes.builder}/p_bowl_signature',
    [('builder-step3-full', 1500)],
    size: Size(390, 1900),
    taps: ['Continuer', 'Continuer'],
  ),
  _Shot(
    '${AppRoutes.builder}/p_bowl_signature',
    [('builder-last-full', 1500)],
    size: Size(390, 1500),
    taps: ['Continuer', 'Continuer', 'Sauce tomate maison', 'Continuer'],
  ),
  _Shot('${AppRoutes.builder}/p_bowl_signature', [
    ('builder-step1-320', 1500),
  ], size: Size(320, 640)),
  _Shot(AppRoutes.login, [('login', 1500)]),
  _Shot(AppRoutes.otp, [('otp', 1500)]),
  _Shot(AppRoutes.search, [('search', 1500)]),
  _Shot(AppRoutes.addresses, [('addresses', 1500)], account: true),
  _Shot(AppRoutes.favorites, [('favorites', 1500)]),
  _Shot(AppRoutes.rewards, [('rewards', 1500)]),
  _Shot(AppRoutes.search, [('search-results', 1500)], taps: ['Burger Express']),
  // States and screens added on 21 November 2026.
  _Shot(AppRoutes.cart, [('cart-empty', 1500)]),
  _Shot(AppRoutes.orders, [('orders-empty', 1500)], noOrders: true),
  _Shot(AppRoutes.cakeBuilder, [('cake', 1500)]),
  _Shot(AppRoutes.cakeBuilder, [('cake-320', 1500)], size: Size(320, 640)),
  _Shot(AppRoutes.helpCenter, [('help', 1500)], account: true),
  _Shot(AppRoutes.claim, [('claim', 1500)], account: true),
  _Shot(AppRoutes.reviews, [('reviews', 1500)], account: true),
  _Shot(AppRoutes.notifications, [('notifications', 1500)]),
  _Shot(AppRoutes.privacy, [('privacy', 1500)]),
  _Shot(AppRoutes.profile, [('profile', 1500)], signedIn: true),
  _Shot(AppRoutes.coupons, [('coupons', 1500)]),
  _Shot(AppRoutes.zone, [('zone', 1500)], account: true),
  _Shot(AppRoutes.zoneUnavailable, [('zone-unavailable', 1500)]),
  _Shot(AppRoutes.addressEdit, [('address-edit', 1500)], account: true),
  _Shot(AppRoutes.signup, [('signup', 1500)]),
  _Shot(AppRoutes.language, [('language', 1500)]),
];

void main() {
  if (!_enabled) {
    test('redesign captures are opt-in', () {}, skip: true);
    return;
  }
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final cache = Directory('${Directory.systemTemp.path}/express-redesign')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });

  for (final shot in _shots) {
    testWidgets('capture ${shot.frames.last.$1}', (tester) async {
      tester.view.physicalSize = shot.size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final products = DemoCatalog.products();
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      for (var line = 0; line < shot.cartLines; line++) {
        final product = products.firstWhere(
          (p) => p.id == (line == 0 ? 'p_frites' : 'p_bowl_signature'),
        );
        await tester.runAsync(
          () => cart.addItem(
            CartItem.fromBuilder(
              id: 'ci_$line',
              product: product,
              variant: null,
              modifiers: const [],
              quantity: line == 0 ? 2 : 1,
              note: line == 0 ? 'Bien croustillantes' : null,
            ),
          ),
        );
      }
      // Adding a line loads the cart; an empty cart must be loaded explicitly.
      if (shot.cartLines == 0) await tester.runAsync(cart.init);
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final orderRepository = shot.noOrders ? _NoOrders() : _DemoPayments();
      final orders = OrderController(orderRepository);
      if (shot.account) {
        await tester.runAsync(session.loadZones);
        await tester.runAsync(session.loadAddresses);
        await tester.runAsync(orders.load);
      }
      if (shot.signedIn) {
        session
          ..user = await MockAuthRepository().fetchCurrentUser()
          ..isAuthenticated = true;
      }
      final router = AppRouter.createRouter(initialLocation: shot.route);
      addTearDown(router.dispose);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MultiProvider(
            providers: [
              ChangeNotifierProvider(
                create: (_) => CatalogController(MockCatalogRepository())
                  ..categories = DemoCatalog.categories
                  ..products = products
                  ..state = LoadState.ready,
              ),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: session),
              Provider<OrderRepository>.value(value: orderRepository),
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider(
                create: (_) => EngagementController(MockEngagementRepository()),
              ),
              ChangeNotifierProvider(
                create: (_) => SupportController(MockSupportRepository()),
              ),
              // No server in captures: API calls fail and show their error state.
              Provider<HttpApiClient>.value(
                value: HttpApiClient(baseUrl: 'http://127.0.0.1:9'),
              ),
              Provider<MapsRepository>.value(
                value: UnavailableMapsRepository(),
              ),
            ],
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: lightTheme,
              routerConfig: router,
            ),
          ),
        ),
      );
      // Decode the photos before the clock starts, so every frame shows
      // them at the moment it claims.
      await tester.pump();
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
      });
      for (final label in shot.taps) {
        for (var elapsed = 0; elapsed < 900; elapsed += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.ensureVisible(find.text(label).first);
        await tester.pump();
        await tester.tap(find.text(label).first);
        // The tap may bring new photos on screen: decode them too.
        for (var elapsed = 0; elapsed < 400; elapsed += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.runAsync(() async {
          for (final element in find.byType(Image).evaluate()) {
            await precacheImage((element.widget as Image).image, element);
          }
        });
      }
      for (final (name, afterMs) in shot.frames) {
        for (var elapsed = 0; elapsed < afterMs; elapsed += 20) {
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(tester.takeException(), isNull, reason: name);
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('$_dir/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      // Let the splash timer and any pending navigation finish.
      await tester.pump(const Duration(seconds: 8));
      // The code screen counts down before allowing a new code.
      await tester.pump(const Duration(seconds: 70));
    });
  }
}
