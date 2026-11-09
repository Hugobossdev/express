import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;
import 'fixtures/demo_catalog.dart';
import 'fixtures/mock_repositories.dart';

/// Opt-in design evidence: `flutter test test/polish_capture_test.dart
/// --dart-define=CAPTURE_POLISH=before` (or `after`).
const _phase = String.fromEnvironment('CAPTURE_POLISH');

const _screens = <String, String>{
  'home': AppRoutes.home,
  'explore': AppRoutes.explore,
  'catalog': AppRoutes.catalog,
  'product-classic': '${AppRoutes.product}/p_frites',
  'product-configurable': '${AppRoutes.product}/p_bowl_signature',
  'builder': '${AppRoutes.builder}/p_bowl_signature',
  'cart': AppRoutes.cart,
};

/// Bounded settling: some screens keep a progress indicator running.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  if (_phase.isEmpty) {
    test('polish captures are opt-in', () {}, skip: true);
    return;
  }
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-polish-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });

  for (final entry in _screens.entries) {
    testWidgets('capture ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final products = DemoCatalog.products();
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      if (entry.key == 'cart') {
        final frites = products.firstWhere((p) => p.id == 'p_frites');
        await tester.runAsync(
          () => cart.addItem(
            CartItem.fromBuilder(
              id: 'ci_1',
              product: frites,
              variant: null,
              modifiers: const [],
              quantity: 2,
              note: 'Bien croustillantes',
            ),
          ),
        );
      }
      final router = AppRouter.createRouter(initialLocation: entry.value);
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
              ChangeNotifierProvider(
                create: (_) => SessionController(
                  auth: MockAuthRepository(),
                  delivery: MockDeliveryRepository(),
                ),
              ),
              ChangeNotifierProvider(
                create: (_) => OrderController(MockOrderRepository()),
              ),
              ChangeNotifierProvider(
                create: (_) => EngagementController(MockEngagementRepository()),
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
      await _settle(tester);
      await tester.runAsync(() async {
        for (final element in find.byType(Image).evaluate()) {
          await precacheImage((element.widget as Image).image, element);
        }
      });
      await _settle(tester);
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File(
          '../docs/testing/evidence/express-polish-20261108/$_phase/${entry.key}.png',
        );
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
}
