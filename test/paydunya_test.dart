import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;
import 'fixtures/api_fixtures.dart';
import 'fixtures/mock_repositories.dart';

http.Response ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);
Map<String, dynamic> order({String status = 'PROCESSING'}) => {
  'id': 'isolated-order',
  'status': 'CREATED',
  'paymentMethod': 'paydunya',
  'paymentStatus': status,
  'subtotal': 2300,
  'deliveryFee': 300,
  'serviceFee': 0,
  'discount': 0,
};

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  const devCapture = bool.fromEnvironment('CAPTURE_PAYDUNYA_DEV');
  if (!visual.captureEnabled && !devCapture) return;
  await tester.runAsync(() async {
    final image =
        await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final folder = devCapture
        ? 'paydunya-dev-final-20261103'
        : 'paydunya-20261103';
    final file = File('../docs/testing/evidence/$folder/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-paydunya-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  test('PayDunya capabilities, order method and secure redirect use the server contract', () async {
    final paths = <String>[];
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        paths.add(request.url.path);
        if (request.url.path.endsWith('/payment-options')) {
          return ok({'provider': 'paydunya', 'mode': 'redirect'});
        }
        if (request.url.path.endsWith('/payment-intents')) {
          return ok({
            'provider': 'paydunya',
            'mock': false,
            'checkoutUrl':
                'https://app.paydunya.com/checkout/invoice/unit_invoice',
          });
        }
        if (request.method == 'POST') {
          expect(request.body, contains('"paymentMethod":"paydunya"'));
        }
        return ok(order());
      }),
    )..accessToken = 'unit-token';
    final repository = HttpOrderRepository(api);
    expect((await repository.fetchPaymentOptions()).mode, PaymentMode.redirect);
    final draft = (await repository.fetchOrder('isolated-order'))!;
    expect(draft.paymentMethodLabel, 'PayDunya');
    final created = await repository.createOrder(
      draft,
      quoteId: 'isolated-quote',
    );
    final launch =
        await repository.resumePayment(created.id) as RedirectPayment;
    expect(launch.url.host, 'app.paydunya.com');
    expect(paths.where((path) => path.endsWith('/orders')), hasLength(1));
  });

  testWidgets(
    'provider return reloads the order; query status and token never settle it',
    (tester) async {
      final reads = <String>[];
      var writes = 0;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          if (request.method == 'GET') {
            reads.add(request.url.path);
          } else {
            writes++;
          }
          if (request.url.path.endsWith('/checkout/payment-options')) {
            return ok({'provider': 'paydunya', 'mode': 'redirect'});
          }
          return ok(order());
        }),
      )..accessToken = 'unit-token';
      final repository = HttpOrderRepository(api);
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      final router = AppRouter.createRouter(
        initialLocation:
            '${AppRoutes.payment}/isolated-order?token=forged&status=completed',
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderRepository>.value(value: repository),
            ChangeNotifierProvider.value(value: cart),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(reads, [
        '/api/v1/orders/isolated-order',
        '/api/v1/checkout/payment-options',
      ]);
      expect(writes, 0);
      expect(find.text('Paiement sécurisé avec PayDunya'), findsOneWidget);
      expect(find.textContaining('Payer · '), findsOneWidget);
      expect(find.text('Carte bancaire'), findsOneWidget);
      expect(find.textContaining('ne peut plus être modifié'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      cart.dispose();
    },
  );

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'PayDunya processing remains payable, loading/error states at $width',
      (tester) async {
        visual.viewport(tester, width);
        final response = Completer<http.Response>();
        var fail = false;
        final api = HttpApiClient(
          baseUrl: 'https://api.example.test/api/v1',
          client: MockClient(
            (request) async => fail
                ? http.Response('{}', 503)
                : request.url.path.endsWith('/checkout/payment-options')
                ? ok({'provider': 'paydunya', 'mode': 'redirect'})
                : response.future,
          ),
        )..accessToken = 'unit-token';
        final repository = HttpOrderRepository(api);
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repository),
              ChangeNotifierProvider.value(value: cart),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const ServerPaymentPage(orderId: 'isolated-order'),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        await capture(tester, key, 'loading-${width.toInt()}');
        response.complete(ok(order()));
        await tester.pumpAndSettle();
        expect(find.text('Paiement sécurisé avec PayDunya'), findsOneWidget);
        final payButtons = find.byWidgetPredicate(
          (widget) =>
              widget is ElevatedButton &&
              widget.child is Text &&
              ((widget.child as Text).data ?? '').startsWith('Payer · '),
        );
        expect(payButtons, findsOneWidget);
        // Nothing is preselected: the customer chooses the method first.
        expect(tester.widget<ElevatedButton>(payButtons).onPressed, isNull);
        await tester.tap(find.text('Carte bancaire'));
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(payButtons).onPressed, isNotNull);
        expect(find.textContaining('ne peut plus être modifié'), findsNothing);
        expect(tester.takeException(), isNull);
        await capture(tester, key, 'processing-${width.toInt()}');
        // A new order context must show its read failure and a retry, without a fake success.
        fail = true;
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repository),
              ChangeNotifierProvider.value(value: cart),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const ServerPaymentPage(
                  orderId: 'another-isolated-order',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Actualiser'), findsOneWidget);
        expect(find.text('Carte bancaire'), findsNothing);
        expect(tester.takeException(), isNull);
        await capture(tester, key, 'error-${width.toInt()}');
        await tester.pumpWidget(const SizedBox());
        cart.dispose();
      },
    );
  }

  test('sandbox environment survives parsing and caching; verification only accepts an owned server result', () async {
    var responseStatus = 'PROCESSING';
    var fail = false;
    final keys = <String?>[];
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/payment-options')) {
          return ok({
            'provider': 'paydunya',
            'mode': 'redirect',
            'environment': 'test',
          });
        }
        if (request.url.path.endsWith('/payment/refresh')) {
          expect(request.method, 'POST');
          expect(request.headers['Authorization'], 'Bearer unit-token');
          expect(request.body, '{}');
          keys.add(request.headers['Idempotency-Key']);
          if (fail) return http.Response('{}', 503);
          return ok({
            'orderId': 'isolated-order',
            'paymentStatus': responseStatus,
            'environment': 'test',
          });
        }
        return ok({...order(), 'paymentEnvironment': 'test'});
      }),
    )..accessToken = 'unit-token';
    final repository = HttpOrderRepository(api);
    expect(
      (await repository.fetchPaymentOptions()).environment,
      PaymentEnvironment.test,
    );
    final recorded = (await repository.fetchOrder('isolated-order'))!;
    expect(recorded.paymentMethodLabel, 'PayDunya (test)');
    expect(recorded.paymentEnvironment, PaymentEnvironment.test);
    expect(
      CustomerOrder.fromJson(recorded.toJson()).paymentEnvironment,
      PaymentEnvironment.test,
    );
    final unknown = CustomerOrder.fromJson({
      ...recorded.toJson(),
      'paymentStatus': 'invented',
      'productionStatus': 'invented',
      'deliveryStatus': 'invented',
    });
    expect(unknown.paymentStatus, PaymentStatus.unknown);
    expect(unknown.productionStatus, ProductionStatus.unknown);
    expect(unknown.deliveryStatus, DeliveryStatus.unknown);
    expect(
      recorded.copyWith(paymentStatus: PaymentStatus.paid).paymentEnvironment,
      PaymentEnvironment.test,
    );
    await repository.refreshPayment('isolated-order');
    responseStatus = 'INVENTED_STATUS';
    await expectLater(
      repository.refreshPayment('isolated-order'),
      throwsA(isA<ApiException>()),
    );
    fail = true;
    await expectLater(
      repository.refreshPayment('isolated-order'),
      throwsA(isA<ApiException>()),
    );
    expect(recorded.paymentStatus, PaymentStatus.processing);
    expect(keys.every((key) => key != null && key.isNotEmpty), isTrue);
    expect(keys.toSet(), hasLength(3));
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'sandbox is explicit and checks failure then verified success at $width',
      (tester) async {
        visual.viewport(tester, width);
        var fail = true;
        var paymentStatus = 'PROCESSING';
        var checks = 0;
        final api = HttpApiClient(
          baseUrl: 'https://api.example.test/api/v1',
          client: MockClient((request) async {
            if (request.url.path.endsWith('/payment/refresh')) {
              checks++;
              if (fail) return http.Response('{}', 503);
              paymentStatus = 'SUCCEEDED';
              return ok({
                'orderId': 'isolated-order',
                'paymentStatus': paymentStatus,
                'environment': 'test',
              });
            }
            return ok({
              ...order(status: paymentStatus),
              'paymentEnvironment': 'test',
              'status': paymentStatus == 'SUCCEEDED' ? 'CONFIRMED' : 'CREATED',
            });
          }),
        )..accessToken = 'unit-token';
        final repository = HttpOrderRepository(api);
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        final key = GlobalKey();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              Provider<OrderRepository>.value(value: repository),
              ChangeNotifierProvider.value(value: cart),
            ],
            child: RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: lightTheme,
                home: const ServerPaymentPage(orderId: 'isolated-order'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('PayDunya (mode test)'), findsOneWidget);
        expect(find.textContaining('Aucun débit réel.'), findsOneWidget);
        expect(checks, 0);
        await tester.tap(find.text('Vérifier le paiement'));
        await tester.pumpAndSettle();
        expect(checks, 1);
        expect(find.textContaining('ne peut plus être modifié'), findsNothing);
        expect(find.text('Actualiser'), findsOneWidget);
        await capture(tester, key, 'sandbox-error-${width.toInt()}');
        fail = false;
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
        expect(checks, 2);
        expect(
          find.text('Paiement de test confirmé, aucun débit réel.'),
          findsOneWidget,
        );
        expect(find.text('Vérifier le paiement'), findsNothing);
        expect(
          find.textContaining('ne peut plus être modifié'),
          findsOneWidget,
        );
        expect(find.text('PayDunya (mode test)'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await capture(tester, key, 'sandbox-confirmed-${width.toInt()}');
        await tester.pumpWidget(const SizedBox());
        cart.dispose();
      },
    );
  }
}
