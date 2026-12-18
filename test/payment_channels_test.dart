// Payment channels (lot 2): Orange Money, MTN MoMo, Moov Money, Wave, card.
// All HTTP is replaced by MockClient; no provider, account or real money.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/mock_repositories.dart';

http.Response ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> orderJson({
  String status = 'CREATED',
  String paymentStatus = 'PROCESSING',
}) => {
  'id': 'order-1',
  'status': status,
  'paymentMethod': 'saspay',
  'paymentStatus': paymentStatus,
  'subtotal': 2300,
  'deliveryFee': 300,
  'serviceFee': 0,
  'discount': 0,
};

const channels = [
  {
    'id': 'orange-money-ci',
    'label': 'Orange Money',
    'flow': 'otp',
    'requiresPhone': true,
    'ussd': '#144*82#',
  },
  {'id': 'mtn-ci', 'label': 'MTN MoMo', 'flow': 'push', 'requiresPhone': true},
  {
    'id': 'moov-ci',
    'label': 'Moov Money',
    'flow': 'push',
    'requiresPhone': true,
  },
  {'id': 'wave-ci', 'label': 'Wave', 'flow': 'redirect', 'requiresPhone': true},
  {
    'id': 'card',
    'label': 'Carte bancaire',
    'flow': 'redirect',
    'requiresPhone': false,
  },
];

var _intentSeq = 0;
Map<String, dynamic> intent(
  String channel,
  String status, {
  Map<String, dynamic>? nextAction,
  String? failure,
}) => {
  'id': 'intent-${++_intentSeq}',
  'orderId': 'order-1',
  'provider': 'saspay',
  'mock': false,
  'channel': channel,
  'status': status,
  'amount': 2600,
  'currency': 'XOF',
  'payerPhoneLast4': '8646',
  if (nextAction != null) 'nextAction': nextAction,
  if (failure != null) 'failureMessage': failure,
};

Map<String, dynamic> saspayOptions() => {
  'provider': 'saspay',
  'mode': 'redirect',
  'environment': 'live',
  'channels': channels,
};

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 1000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Ivorian numbers are normalized like the server rule', () {
    expect(normalizeIvorianPhone('+225 07 77 56 86 46'), '0777568646');
    expect(normalizeIvorianPhone('00225 0153401679'), '0153401679');
    expect(normalizeIvorianPhone('05.55.55.55.55'), '0555555555');
    for (final bad in ['0277568646', '077756864', '+33612345678', '']) {
      expect(normalizeIvorianPhone(bad), isNull, reason: bad);
    }
  });

  test('options keep server channels in order, drop unknown ones, and fall back to the card page', () async {
    var body = <String, dynamic>{
      ...saspayOptions(),
      'channels': [
        ...channels,
        {'id': 'djamo', 'label': 'Djamo', 'flow': 'push'},
        {'id': 'mtn-ci', 'label': 'MTN', 'flow': 'teleport'},
      ],
    };
    final repository = HttpOrderRepository(
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((_) async => ok(body)),
      )..accessToken = 'token',
    );
    final options = await repository.fetchPaymentOptions();
    expect(options.channels.map((c) => c.id), [
      'orange-money-ci',
      'mtn-ci',
      'moov-ci',
      'wave-ci',
      'card',
    ]);
    expect(options.channels.first.flow, PaymentFlow.otp);
    expect(options.channels.first.ussd, '#144*82#');
    expect(options.online, isTrue);
    body = {'provider': 'saspay', 'mode': 'redirect'};
    expect((await repository.fetchPaymentOptions()).channels.map((c) => c.id), [
      'card',
    ]);
    body = {'provider': 'saspay', 'mode': 'redirect', 'channels': []};
    expect((await repository.fetchPaymentOptions()).online, isFalse);
  });

  test('a channel attempt sends payer data, replays a lost response with the same key, then starts fresh', () async {
    final requests = <http.Request>[];
    var lose = true;
    final repository = HttpOrderRepository(
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          requests.add(request);
          if (lose) {
            lose = false;
            return http.Response('{}', 503);
          }
          return ok(
            intent(
              'orange-money-ci',
              'FAILED',
              failure: 'Le code OTP saisi est invalide.',
            ),
          );
        }),
      )..accessToken = 'token',
    );
    Future<PaymentAttempt> pay(String otp) => repository.startChannelPayment(
      'order-1',
      channel: 'orange-money-ci',
      phone: '0777568646',
      otp: otp,
    );
    await expectLater(pay('8562'), throwsA(isA<ApiException>()));
    final failed = await pay('8562');
    expect(failed.failed, isTrue);
    expect(failed.failureMessage, 'Le code OTP saisi est invalide.');
    expect(failed.payerPhoneLast4, '8646');
    expect(repository.latestAttempt('order-1')?.id, failed.id);
    await pay('8562');
    expect(jsonDecode(requests.first.body), {
      'orderId': 'order-1',
      'channel': 'orange-money-ci',
      'payer': {'phone': '0777568646', 'otp': '8562'},
    });
    final keys = requests.map((r) => r.headers['Idempotency-Key']).toList();
    expect(keys[0], keys[1]);
    expect(keys[2], isNot(keys[1]));
  });

  test('next actions accept HTTPS pages and only the local Wave simulator over HTTP', () async {
    Map<String, dynamic>? next;
    final repository = HttpOrderRepository(
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (_) async => ok(intent('wave-ci', 'PROCESSING', nextAction: next)),
        ),
      )..accessToken = 'token',
    );
    Future<PaymentNextAction?> action(Map<String, dynamic> value) async {
      next = value;
      return (await repository.startChannelPayment(
        'order-1',
        channel: 'wave-ci',
        phone: '0700000001',
      )).nextAction;
    }

    final wave = await action({
      'type': 'redirect',
      'url': 'https://pay.wave.com/c/cos-1?a=2600&c=XOF',
    });
    expect((wave! as OpenPaymentPage).url.host, 'pay.wave.com');
    expect(
      await action({
        'type': 'redirect',
        'url': 'http://10.0.2.2:3000/api/v1/payments/mock/wave/x?expires=1&signature=a',
      }),
      isA<OpenPaymentPage>(),
    );
    expect(
      await action({'type': 'redirect', 'url': 'http://evil.test/pay'}),
      isNull,
    );
    expect(
      await action({'type': 'redirect', 'url': 'https://u:p@pay.wave.com/c'}),
      isNull,
    );
    expect(
      await action({'type': 'await_confirmation'}),
      isA<AwaitPhoneConfirmation>(),
    );
    expect(await action({'type': 'simulation'}), isA<SimulateCardPayment>());
  });

  test(
    'a SasPay MTN attempt answered with a page opens it instead of waiting',
    () async {
      final repository = HttpOrderRepository(
        HttpApiClient(
          baseUrl: 'https://api.example.test/api/v1',
          client: MockClient(
            (_) async => ok(
              intent(
                'mtn-ci',
                'PROCESSING',
                nextAction: {
                  'type': 'redirect',
                  'url': 'https://pay.saspay.me/checkout/x',
                },
              ),
            ),
          ),
        )..accessToken = 'token',
      );
      final attempt = await repository.startChannelPayment(
        'order-1',
        channel: 'mtn-ci',
        phone: '0555555550',
      );
      expect(attempt.nextAction, isA<OpenPaymentPage>());
      expect(
        (attempt.nextAction! as OpenPaymentPage).url.host,
        'pay.saspay.me',
      );
    },
  );

  test('status checks expose the attempt and the order outcome', () async {
    final repository = HttpOrderRepository(
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (_) async => ok({
            'orderId': 'order-1',
            'paymentStatus': 'FAILED',
            'orderStatus': 'CREATED',
            'orderPaymentStatus': 'PROCESSING',
            'attempt': {
              'id': 'intent-1',
              'channel': 'mtn-ci',
              'status': 'FAILED',
              'failureMessage': 'Délai dépassé.',
            },
          }),
        ),
      )..accessToken = 'token',
    );
    final refresh = await repository.refreshPayment('order-1');
    expect(refresh.orderConfirmed, isFalse);
    expect(refresh.orderCancelled, isFalse);
    expect(refresh.attempt?.channel, 'mtn-ci');
    expect(refresh.attempt?.failed, isTrue);
    expect(refresh.attempt?.failureMessage, 'Délai dépassé.');
  });

  testWidgets(
    'Orange failure keeps the order payable; MTN then waits on the phone and confirms',
    (tester) async {
      phone(tester);
      ServerPaymentPage.pollInterval = const Duration(seconds: 1);
      addTearDown(
        () => ServerPaymentPage.pollInterval = const Duration(seconds: 4),
      );
      final intents = <Map<String, dynamic>>[];
      var checks = 0;
      var confirmed = false;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/checkout/payment-options')) {
            return ok(saspayOptions());
          }
          if (path.endsWith('/payment-intents')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            intents.add(body);
            return ok(
              body['channel'] == 'orange-money-ci'
                  ? intent(
                      'orange-money-ci',
                      'FAILED',
                      failure: 'Le code OTP saisi est invalide.',
                    )
                  : intent(
                      'mtn-ci',
                      'PROCESSING',
                      nextAction: {'type': 'await_confirmation'},
                    ),
            );
          }
          if (path.endsWith('/payment/refresh')) {
            checks++;
            confirmed = checks >= 2;
            return ok({
              'orderId': 'order-1',
              'paymentStatus': confirmed ? 'SUCCEEDED' : 'PROCESSING',
              'orderStatus': confirmed ? 'CONFIRMED' : 'CREATED',
              'orderPaymentStatus': confirmed ? 'SUCCEEDED' : 'PROCESSING',
              'attempt': {
                'id': 'intent-x',
                'channel': 'mtn-ci',
                'status': confirmed ? 'SUCCEEDED' : 'PROCESSING',
              },
            });
          }
          if (path.endsWith('/orders')) return ok({'items': []});
          return ok(
            confirmed
                ? orderJson(status: 'CONFIRMED', paymentStatus: 'SUCCEEDED')
                : orderJson(),
          );
        }),
      )..accessToken = 'token';
      final repository = HttpOrderRepository(api);
      final orders = OrderController(repository);
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      final router = GoRouter(
        initialLocation: '/paiement/order-1',
        routes: [
          GoRoute(
            path: '/paiement/:id',
            builder: (_, s) =>
                ServerPaymentPage(orderId: s.pathParameters['id']),
          ),
          GoRoute(
            path: '/commande-confirmee/:id',
            builder: (_, s) => const Scaffold(body: Text('Commande confirmée')),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderRepository>.value(value: repository),
            ChangeNotifierProvider.value(value: orders),
            ChangeNotifierProvider.value(value: cart),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Orange Money',
        'MTN MoMo',
        'Moov Money',
        'Wave',
        'Carte bancaire',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      // Cash is decided at order creation: never offered for an existing order.
      expect(find.text('Espèces à la livraison'), findsNothing);
      final submit = find.byKey(const ValueKey('pay-submit'));
      expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);

      await tester.ensureVisible(find.text('Orange Money'));
      await tester.tap(find.text('Orange Money'));
      await tester.pumpAndSettle();
      expect(find.text('Composer #144*82#'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('pay-phone')),
        '07 77 56 86 46',
      );
      await tester.enterText(find.byKey(const ValueKey('pay-otp')), '1111');
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(intents.single, {
        'orderId': 'order-1',
        'channel': 'orange-money-ci',
        'payer': {'phone': '0777568646', 'otp': '1111'},
      });
      expect(
        find.byKey(const ValueKey('payment-attempt-failed')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Le code OTP saisi est invalide.'),
        findsOneWidget,
      );
      expect(find.text('Orange Money'), findsOneWidget);

      // The list settles after the first scroll: scroll again once it has.
      await tester.ensureVisible(find.text('MTN MoMo'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('MTN MoMo'));
      await tester.tap(find.text('MTN MoMo'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-otp')), findsNothing);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(intents.last['channel'], 'mtn-ci');
      expect(intents.last['payer'], {'phone': '0777568646'});
      expect(
        find.byKey(const ValueKey('payment-waiting-phone')),
        findsOneWidget,
      );
      expect(find.text('Valide le paiement sur ton téléphone'), findsOneWidget);
      expect(find.text('Changer de moyen de paiement'), findsOneWidget);
      for (var i = 0; i < 4 && !confirmed; i++) {
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(checks, greaterThanOrEqualTo(2));
      expect(find.text('Commande confirmée'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      orders.dispose();
      cart.dispose();
    },
  );

  testWidgets('a slow payment check is never run twice at once', (
    tester,
  ) async {
    phone(tester);
    ServerPaymentPage.pollInterval = const Duration(seconds: 1);
    addTearDown(
      () => ServerPaymentPage.pollInterval = const Duration(seconds: 4),
    );
    var inFlight = 0, maxInFlight = 0, checks = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/checkout/payment-options')) {
          return ok(saspayOptions());
        }
        if (path.endsWith('/payment-intents')) {
          return ok(
            intent(
              'mtn-ci',
              'PROCESSING',
              nextAction: {'type': 'await_confirmation'},
            ),
          );
        }
        if (path.endsWith('/payment/refresh')) {
          checks++;
          inFlight++;
          if (inFlight > maxInFlight) maxInFlight = inFlight;
          // Slower than three ticks of the poll.
          await Future<void>.delayed(const Duration(milliseconds: 3500));
          inFlight--;
          return ok({
            'orderId': 'order-1',
            'paymentStatus': 'PROCESSING',
            'orderStatus': 'CREATED',
            'orderPaymentStatus': 'PROCESSING',
            'attempt': {
              'id': 'intent-x',
              'channel': 'mtn-ci',
              'status': 'PROCESSING',
            },
          });
        }
        if (path.endsWith('/orders')) return ok({'items': []});
        return ok(orderJson());
      }),
    )..accessToken = 'token';
    final repository = HttpOrderRepository(api);
    final orders = OrderController(repository);
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    final router = GoRouter(
      initialLocation: '/paiement/order-1',
      routes: [
        GoRoute(
          path: '/paiement/:id',
          builder: (_, s) => ServerPaymentPage(orderId: s.pathParameters['id']),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrderRepository>.value(value: repository),
          ChangeNotifierProvider.value(value: orders),
          ChangeNotifierProvider.value(value: cart),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('MTN MoMo'));
    await tester.tap(find.text('MTN MoMo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pay-phone')),
      '07 77 56 86 46',
    );
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('pay-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('payment-waiting-phone')), findsOneWidget);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(checks, greaterThanOrEqualTo(2));
    expect(maxInFlight, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4));
    router.dispose();
    orders.dispose();
    cart.dispose();
  });

  // PAY-06 / PAY-07 : un refus serveur codé est expliqué, jamais avalé.
  http.Response refused(int status, String code, String message) =>
      http.Response(
        jsonEncode({
          'success': false,
          'error': {'code': code, 'message': message},
        }),
        status,
        headers: {'content-type': 'application/json'},
      );

  Future<void> payMtn(WidgetTester tester, MockClient client) async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: client,
    )..accessToken = 'token';
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    addTearDown(cart.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrderRepository>.value(value: HttpOrderRepository(api)),
          ChangeNotifierProvider.value(value: cart),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: const ServerPaymentPage(orderId: 'order-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('MTN MoMo'));
    await tester.tap(find.text('MTN MoMo'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('pay-phone')),
      '07 77 56 86 46',
    );
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('pay-submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('payment-waiting-phone')), findsOneWidget);
  }

  testWidgets(
    'switching method while the push waits on the phone shows the 409 and keeps waiting',
    (tester) async {
      phone(tester);
      var attempts = 0;
      await payMtn(
        tester,
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/checkout/payment-options')) {
            return ok(saspayOptions());
          }
          if (path.endsWith('/payment-intents')) {
            return ++attempts == 1
                ? ok(
                    intent(
                      'mtn-ci',
                      'PROCESSING',
                      nextAction: {'type': 'await_confirmation'},
                    ),
                  )
                : refused(
                    409,
                    'PAYMENT_ATTEMPT_IN_PROGRESS',
                    'Un paiement attend encore votre validation sur votre téléphone. Patientez quelques instants.',
                  );
          }
          if (path.endsWith('/payment/refresh')) {
            return ok({
              'orderId': 'order-1',
              'paymentStatus': 'PROCESSING',
              'orderStatus': 'CREATED',
              'orderPaymentStatus': 'PROCESSING',
            });
          }
          if (path.endsWith('/orders')) return ok({'items': []});
          return ok(orderJson());
        }),
      );
      await tester.tap(find.text('Changer de moyen de paiement'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Wave'));
      await tester.tap(find.text('Wave'));
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('pay-submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(attempts, 2);
      expect(
        find.text(
          'Un paiement est déjà en cours sur cette commande. Valide-le sur ton téléphone ou patiente environ deux minutes, puis réessaie.',
        ),
        findsOneWidget,
      );
      // Attendre : la demande en cours est de nouveau suivie.
      expect(
        find.byKey(const ValueKey('payment-waiting-phone')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'an uncertain attempt is explained at the first check instead of a silent wait',
    (tester) async {
      phone(tester);
      var checks = 0;
      await payMtn(
        tester,
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/checkout/payment-options')) {
            return ok(saspayOptions());
          }
          if (path.endsWith('/payment-intents')) {
            return ok(
              intent(
                'mtn-ci',
                'PROCESSING',
                nextAction: {'type': 'await_confirmation'},
              ),
            );
          }
          if (path.endsWith('/payment/refresh')) {
            checks++;
            return refused(
              503,
              'PAYMENT_UNCERTAIN',
              'L’opérateur n’a pas répondu à la demande de paiement.',
            );
          }
          if (path.endsWith('/orders')) return ok({'items': []});
          return ok(orderJson());
        }),
      );
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(checks, 1);
      expect(
        find.textContaining(
          'L’opérateur n’a pas répondu à la demande de paiement',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('cette commande ne peut plus être payée'),
        findsOneWidget,
      );
      // Plus d'attente affichée ni de nouveau paiement proposé, et plus de sondage.
      expect(find.byKey(const ValueKey('payment-waiting-phone')), findsNothing);
      expect(find.text('Wave'), findsNothing);
      await tester.pump(const Duration(seconds: 8));
      expect(checks, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a malformed phone number is refused before any request', (
    tester,
  ) async {
    phone(tester);
    var intents = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/checkout/payment-options')) {
          return ok(saspayOptions());
        }
        if (request.url.path.endsWith('/payment-intents')) intents++;
        return ok(orderJson());
      }),
    )..accessToken = 'token';
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrderRepository>.value(value: HttpOrderRepository(api)),
          ChangeNotifierProvider.value(value: cart),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: const ServerPaymentPage(orderId: 'order-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Wave'));
    await tester.tap(find.text('Wave'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('pay-phone')));
    await tester.enterText(find.byKey(const ValueKey('pay-phone')), '02 12 34');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pay-submit')));
    await tester.pumpAndSettle();
    expect(intents, 0);
    expect(
      find.text(
        'Numéro ivoirien attendu : 10 chiffres commençant par 01, 05 ou 07.',
      ),
      findsWidgets,
    );
    await tester.pumpWidget(const SizedBox());
    cart.dispose();
  });

  for (final legacy in [
    '/paiement-demo/order-1?token=forged',
    '/paiement-demo?commande=order-1',
  ]) {
    testWidgets('former payment link $legacy lands on the new route', (
      tester,
    ) async {
      phone(tester);
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (request) async =>
              request.url.path.endsWith('/checkout/payment-options')
              ? ok(saspayOptions())
              : ok(orderJson()),
        ),
      )..accessToken = 'token';
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      final router = AppRouter.createRouter(initialLocation: legacy);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<OrderRepository>.value(value: HttpOrderRepository(api)),
            ChangeNotifierProvider.value(value: cart),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final uri = router.routeInformationProvider.value.uri;
      expect(uri.path, startsWith(AppRoutes.payment));
      expect(uri.path, isNot(contains('paiement-demo')));
      expect(find.text('Orange Money'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      cart.dispose();
    });
  }

  test('orders name the chosen operator next to SasPay', () async {
    var json = {...orderJson(), 'paymentChannel': 'orange-money-ci'};
    final repository = HttpOrderRepository(
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((_) async => ok(json)),
      )..accessToken = 'token',
    );
    expect(
      (await repository.fetchOrder('order-1'))!.paymentMethodLabel,
      'Orange Money · SasPay',
    );
    json = {...json, 'paymentChannel': 'wave-ci', 'paymentEnvironment': 'test'};
    expect(
      (await repository.fetchOrder('order-1'))!.paymentMethodLabel,
      'Wave · SasPay (test)',
    );
    json = {...orderJson(), 'paymentChannel': 'djamo'};
    expect(
      (await repository.fetchOrder('order-1'))!.paymentMethodLabel,
      'SasPay',
    );
  });
}
