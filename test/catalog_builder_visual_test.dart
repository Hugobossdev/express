import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';
import 'package:miadounou/theme.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'corrections_ui_test.dart' as visual;

Future<void> capture(GlobalKey key, String name) async {
  final picture =
      await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
          .toImage(pixelRatio: 1);
  final bytes = await picture.toByteData(format: ui.ImageByteFormat.png);
  final file = File('docs/testing/evidence/builder-fixes-20261103/$name.png');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  picture.dispose();
}

void main() {
  if (!const bool.fromEnvironment('CAPTURE_BUILDER_FIXES')) {
    test('builder visual evidence is opt-in', () {}, skip: true);
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-builder-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  for (final width in [360.0, 768.0]) {
    testWidgets('meal and cake form fit at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalog = CatalogController(MockCatalogRepository())
        ..products = [f.meal()]
        ..state = LoadState.ready;
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: f.ImmediatePrices(),
      );
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final key = GlobalKey();
      final router = GoRouter(
        initialLocation: '/meal',
        routes: [
          GoRoute(
            path: '/meal',
            builder: (_, s) =>
                const FoodBuilderPage(productId: 'meal', variantId: 'large'),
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
          child: RepaintBoundary(
            key: key,
            child: MaterialApp.router(theme: lightTheme, routerConfig: router),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => capture(key, 'meal-${width.toInt()}'));
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async => f.ok(
            r.url.path.endsWith('/addresses')
                ? []
                : r.url.path.endsWith('/cake')
                ? {
                    'id': 'cake',
                    'name': 'Gâteau personnalisé',
                    'available': true,
                    'prepMinutes': 60,
                    'modifierGroups': [],
                    'metadata': {
                      'cakeBuilder': {
                        'minimumLeadHours': 36,
                        'maximumAdvanceDays': 180,
                      },
                    },
                  }
                : [],
          ),
        ),
      )..setTokens({'accessToken': 'fixture', 'refreshToken': 'fixture'});
      final cakeKey = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: cakeKey,
          child: MaterialApp(
            theme: lightTheme,
            home: CakeRequestPage(api: api, initialProductId: 'cake'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => capture(cakeKey, 'cake-${width.toInt()}'));
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      catalog.dispose();
      cart.dispose();
      session.dispose();
    });
  }
}
