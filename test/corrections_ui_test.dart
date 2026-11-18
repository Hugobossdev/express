import 'package:miadounou/features/checkout/payment_page.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'dart:convert';

// ignore: implementation_imports
import 'package:google_fonts/google_fonts.dart';
import 'package:google_fonts/src/google_fonts_base.dart' as fonts_for_test;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/reviews_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/support_controller.dart';
import 'package:miadounou/core/notifications/notification_service.dart';
import 'package:miadounou/features/support/reviews_page.dart';
import 'package:miadounou/features/cart/cart_sync_panel.dart';
import 'package:miadounou/features/checkout/checkout_page.dart';
import 'package:miadounou/main.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'corrections_test.dart' as f;
import 'support/flutter_fonts.dart';

const captureEnabled = bool.fromEnvironment('CAPTURE_CORRECTIONS');
Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!captureEnabled) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('docs/testing/evidence/corrections-20261101/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> fonts({bool force = false}) async {
  final sources = jsonDecode(
    await File('test/fixtures/fonts/sources.json').readAsString(),
  ) as List;
  final fontBytes = <String, List<int>>{};
  for (final row in sources) {
    fontBytes[row['source']] = await File('test/fixtures/fonts/${row['file']}')
        .readAsBytes();
  }
  fonts_for_test.httpClient = MockClient((r) async {
    final bytes = fontBytes[r.url.toString()];
    if (bytes == null) throw StateError('Unbundled test font');
    return http.Response.bytes(bytes, 200);
  });
  // Load the theme fonts before any test runs. With an empty font cache
  // (fresh machine, /tmp cleared at boot) the load otherwise lands in the
  // middle of a test and fails it with "animation still running".
  final fontCache = Directory.systemTemp.createTempSync('express-fonts');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => fontCache.path,
      );
  await GoogleFonts.pendingFonts([lightTheme.textTheme.bodyMedium]);
  if (!captureEnabled && !force) return;
  for (final weight in [400, 500, 600, 700, 800]) {
    final bytes = await File('test/fixtures/fonts/Manrope-$weight.ttf')
        .readAsBytes();
    final font = FontLoader('Manrope_${weight == 400 ? 'regular' : weight}')
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await font.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      File(materialIconsPath()).readAsBytes().then(ByteData.sublistView),
    );
  await icons.load();
}

void viewport(WidgetTester t, double width) {
  t.view.physicalSize = Size(width, 850);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(fonts);
  setUp(() {
    final cache = Directory('/tmp/express-corrections-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  for (final width in [360.0, 768.0, 1280.0]) {
    testWidgets(
      'reviews confirm moderation only after response, retry same request at $width',
      (tester) async {
        viewport(tester, width);
        var saved = false;
        final writes = <http.Request>[];
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient((r) async {
            if (r.method == 'POST') {
              writes.add(r);
              if (writes.length == 1) return http.Response('{}', 503);
              saved = true;
              return f.ok({
                'id': 'review',
                'orderId': 'order-1',
                'rating': 5,
                'comment': 'Repas délicieux',
                'status': 'PENDING',
                'createdAt': '2026-11-01T12:00:00Z',
              });
            }
            if (r.url.path.endsWith('/orders')) {
              return f.ok({
                'items': [
                  {
                    'id': 'order-1',
                    'status': 'COMPLETED',
                    'items': [],
                    'deliveryStatus': 'DELIVERED',
                  },
                ],
                'nextCursor': null,
              });
            }
            return f.ok({
              'items': saved
                  ? [
                      {
                        'id': 'review',
                        'orderId': 'order-1',
                        'rating': 5,
                        'comment': 'Repas délicieux',
                        'status': 'PENDING',
                        'createdAt': '2026-11-01T12:00:00Z',
                      },
                    ]
                  : [],
              'nextCursor': null,
            });
          }),
        )..accessToken = 'token';
        final session = SessionController(
          auth: MockAuthRepository(),
          delivery: MockDeliveryRepository(),
        )..isAuthenticated = true;
        final orders = OrderController(HttpOrderRepository(api));
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider(create: (_) => ReviewsRepository(api)),
              ChangeNotifierProvider.value(value: session),
              ChangeNotifierProvider.value(value: orders),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: lightTheme,
              home: RepaintBoundary(
                key: key,
                child: const ReviewsPage(orderId: 'order-1'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextField), 'Repas délicieux');
        await tester.ensureVisible(find.text('Soumettre mon avis'));
        await tester.tap(find.text('Soumettre mon avis'));
        await tester.pumpAndSettle();
        expect(find.text('Choisis une note de 1 à 5 étoiles.'), findsOneWidget);
        expect(writes, isEmpty);
        await tester.tap(find.byTooltip('5 étoiles'));
        await tester.pump();
        await tester.tap(find.text('Soumettre mon avis'));
        await tester.pumpAndSettle();
        expect(find.text('Avis reçu, en attente de modération.'), findsNothing);
        expect(find.text('Vérifier l’envoi'), findsOneWidget);
        await capture(tester, key, 'reviews-retry-${width.toInt()}');
        await tester.ensureVisible(find.text('Vérifier l’envoi'));
        await tester.tap(find.text('Vérifier l’envoi'));
        await tester.pumpAndSettle();
        expect(writes.length, 2);
        expect(writes[0].body, writes[1].body);
        expect(
          writes[0].headers['Idempotency-Key'],
          writes[1].headers['Idempotency-Key'],
        );
        expect(
          find.text('Avis reçu, en attente de modération.'),
          findsOneWidget,
        );
        expect(find.text('5/5 · En attente de modération'), findsOneWidget);
        await tester.pump(const Duration(seconds: 4));
        await tester.ensureVisible(find.text('5/5 · En attente de modération'));
        await capture(tester, key, 'reviews-pending-${width.toInt()}');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        session.dispose();
        orders.dispose();
      },
    );
    testWidgets(
      'payment resume displays the order total rather than an empty cart at $width',
      (tester) async {
        viewport(tester, width);
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient((r) async {
            expect(r.method, 'GET');
            if (r.url.path.endsWith('/checkout/payment-options')) {
              return f.ok({'provider': 'paydunya', 'mode': 'redirect'});
            }
            return f.ok({
              'id': 'order-1',
              'paymentStatus': 'PENDING',
              'subtotal': 7200,
              'deliveryFee': 300,
              'serviceFee': 0,
              'discount': 0,
            });
          }),
        )..accessToken = 'token';
        final repo = HttpOrderRepository(api),
            orders = OrderController(HttpOrderRepository(api));
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: f.Prices(),
        );
        final session = SessionController(
          auth: MockAuthRepository(),
          delivery: MockDeliveryRepository(),
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repo),
              ChangeNotifierProvider.value(value: cart),
              ChangeNotifierProvider.value(value: orders),
              ChangeNotifierProvider.value(value: session),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const PaymentPage(orderId: 'order-1'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Payer · 7 500 FCFA'), findsOneWidget);
        expect(find.text('Carte bancaire'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capture(tester, key, 'payment-resume-${width.toInt()}');
        await tester.pumpWidget(const SizedBox());
        cart.dispose();
        orders.dispose();
        session.dispose();
      },
    );
    testWidgets('cart choice and scheduled checkout fit $width', (
      tester,
    ) async {
      viewport(tester, width);
      final repo = MockCartRepository();
      await tester.runAsync(() => repo.save([f.item('account')]));
      final c = CartController(cart: repo, pricing: f.Prices());
      await tester.runAsync(() => c.init(guestItems: [f.item('guest')]));
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      await tester.runAsync(() => session.loadZones());
      await tester.runAsync(() => session.loadAddresses());
      final key = GlobalKey();
      Future<void> mount(Widget screen) async {
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: c),
              ChangeNotifierProvider.value(value: session),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                locale: const Locale('fr'),
                supportedLocales: const [Locale('fr')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: screen,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(
        Scaffold(
          appBar: AppBar(title: const Text('Confirmer le panier')),
          body: const SingleChildScrollView(child: CartSyncPanel()),
        ),
      );
      await capture(tester, key, 'cart-choice-${width.toInt()}');
      expect(tester.takeException(), isNull);
      await tester.runAsync(() => c.resolve(CartChoice.merge));
      await tester.runAsync(() {
        final now = DateTime.now();
        return c.setRequestedTime(
          DateTime(now.year, now.month, now.day + 2, 9, 30),
        );
      });
      await mount(const CheckoutPage());
      await capture(tester, key, 'checkout-${width.toInt()}');
      expect(tester.takeException(), isNull);
      final selected = c.requestedTime!;
      await tester.ensureVisible(find.text('Modifier la date et l’heure'));
      await tester.tap(find.text('Modifier la date et l’heure'));
      await tester.pumpAndSettle();
      expect(
        DateUtils.isSameDay(
          tester
              .widget<DatePickerDialog>(find.byType(DatePickerDialog))
              .initialDate,
          selected,
        ),
        true,
      );
      await capture(tester, key, 'checkout-date-${width.toInt()}');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TimePickerDialog>(find.byType(TimePickerDialog))
            .initialTime,
        TimeOfDay.fromDateTime(selected),
      );
      await capture(tester, key, 'checkout-time-${width.toInt()}');
      final inputLabel = MaterialLocalizations.of(
        tester.element(find.byType(TimePickerDialog)),
      ).inputTimeModeButtonLabel;
      await tester.tap(find.byTooltip(inputLabel));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), '10');
      await tester.enterText(find.byType(TextField).at(1), '45');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(DateUtils.isSameDay(c.requestedTime, selected), true);
      expect(c.requestedTime!.hour, 10);
      expect(c.requestedTime!.minute, 45);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      session.dispose();
    });
  }
  testWidgets(
    'session expiry replaces every private controller and blocks private route',
    (tester) async {
      final notifications = NotificationService();
      await tester.pumpWidget(MiadounouApp(notificationService: notifications));
      await tester.pump();
      var ctx = tester.element(find.byType(MaterialApp));
      final session = ctx.read<SessionController>();
      final oldOrders = ctx.read<OrderController>(),
          oldCart = ctx.read<CartController>(),
          oldSupport = ctx.read<SupportController>(),
          oldEngagement = ctx.read<EngagementController>();
      session.isAuthenticated = true;
      AppRouter.router.go(AppRoutes.account);
      await tester.pumpAndSettle();
      session.expireSession();
      await tester.pumpAndSettle();
      ctx = tester.element(find.byType(MaterialApp));
      expect(identical(ctx.read<OrderController>(), oldOrders), false);
      expect(ctx.read<OrderController>().orders, isEmpty);
      expect(identical(ctx.read<CartController>(), oldCart), false);
      expect(identical(ctx.read<SupportController>(), oldSupport), false);
      expect(identical(ctx.read<EngagementController>(), oldEngagement), false);
      AppRouter.router.go(AppRoutes.orders);
      await tester.pumpAndSettle();
      expect(
        AppRouter.router.routeInformationProvider.value.uri.path,
        AppRoutes.login,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
