import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/home/home_page.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';
import 'package:miadounou/theme.dart';

import 'data_traceability_test.dart' as fixtures;
import 'corrections_ui_test.dart' as visual;

// Explicit failed transport: no socket, API, order creation or database access.
class OfflineOrders extends MockOrderRepository {
  @override
  Future<CustomerOrder?> fetchOrder(String id) async =>
      throw const ApiException('offline fixture');
  @override
  Future<TrackingSnapshot> fetchTracking(String id) async =>
      throw const ApiException('offline fixture');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-traceability-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'home offer, preferences and failed REST tracking fit at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final p = await fixtures.product();
        final configurable = Product.fromJson({
          ...p.toJson(),
          'configurable': true,
          'variants': [
            const ProductVariant(
              id: 'synthetic-variant',
              label: 'Format standard',
              priceDelta: 0,
              available: true,
              isDefault: true,
            ).toJson(),
          ],
        });
        final catalog = CatalogController(MockCatalogRepository())
          ..products = [configurable]
          ..state = LoadState.ready;
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        final session = SessionController(
          auth: MockAuthRepository(),
          delivery: MockDeliveryRepository(),
        );
        final now = DateTime.utc(2026, 11, 3, 10);
        final order = CustomerOrder(
          id: 'synthetic-order',
          userId: 'synthetic',
          items: [],
          address: Address(
            id: 'address',
            userId: 'synthetic',
            label: 'Maison',
            line1: 'Fixture',
            district: 'Centre',
            city: 'Ville',
            zoneId: 'z',
            createdAt: now,
            updatedAt: now,
          ),
          subtotal: 1000,
          deliveryFee: 500,
          serviceFee: 0,
          paymentMethodLabel: 'Fixture',
          paymentStatus: PaymentStatus.paid,
          orderStatus: OrderStatus.confirmed,
          productionStatus: ProductionStatus.queued,
          deliveryStatus: DeliveryStatus.offered,
          createdAt: now,
          updatedAt: now,
          serverTotal: 1500,
        );
        final orders = OrderController(OfflineOrders())
          ..orders = [order]
          ..state = LoadState.ready
          ..lastSuccessfulRead[order.id] = now;
        final key = GlobalKey();
        Future<void> render(Widget page, String name) async {
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: catalog),
                ChangeNotifierProvider.value(value: cart),
                ChangeNotifierProvider.value(value: session),
                ChangeNotifierProvider.value(value: orders),
              ],
              child: RepaintBoundary(
                key: key,
                child: MaterialApp(
                  theme: lightTheme,
                  home: KeyedSubtree(key: ValueKey(name), child: page),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.runAsync(() async {
            final img =
                await (key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            final capture = File(
              'docs/testing/evidence/express-traceability-fixes-20261103/$name-${width.toInt()}.png',
            );
            await capture.parent.create(recursive: true);
            await capture.writeAsBytes(data!.buffer.asUint8List());
            img.dispose();
          });
        }

        await render(const HomePage(), 'home-offer');
        expect(find.textContaining('Stock TEST'), findsWidgets);
        await render(
          FoodBuilderPage(productId: configurable.id),
          'preferences',
        );
        expect(find.textContaining('Allergènes non vérifiés'), findsNothing);
        await render(OrderTrackingPage(orderId: order.id), 'tracking-error');
        expect(find.text('Suivi à actualiser'), findsOneWidget);
        expect(find.textContaining('Dernière lecture réussie'), findsOneWidget);
        expect(order.timelineIndex, 0);
        await tester.pumpWidget(const SizedBox.shrink());
        catalog.dispose();
        cart.dispose();
        session.dispose();
        orders.dispose();
      },
    );
  }
}
