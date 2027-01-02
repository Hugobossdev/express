import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/checkout/payment_method_picker.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/mock_repositories.dart';
import 'fixtures/slots.dart';

class _Pricing extends MockPricingRepository {
  _Pricing(this.total);
  final int total;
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
    subtotal: 1000,
    deliveryFee: 0,
    serviceFee: 0,
    discount: 1000 - total,
    quoteId: 'q',
    validFor: const Duration(minutes: 10),
  );
}

Map<String, dynamic> _order({
  String status = 'CONFIRMED',
  String paymentStatus = 'SUCCEEDED',
}) => {
  'id': 'order-1',
  'status': status,
  'paymentMethod': 'free',
  'paymentStatus': paymentStatus,
  'subtotal': 1000,
  'discount': 1000,
};

http.Response _ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

Future<List<Map<String, dynamic>>> _open(
  WidgetTester tester,
  int total, {
  bool lostAnswer = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bodies = <Map<String, dynamic>>[];
  final repository = HttpOrderRepository(
    HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/payment-options')) {
          return _ok({
            'provider': 'saspay',
            'mode': 'redirect',
            'environment': 'live',
            'minimumAmount': 200,
            'cashOnDelivery': true,
            'channels': [
              {
                'id': 'card',
                'label': 'Carte bancaire',
                'flow': 'redirect',
                'requiresPhone': false,
              },
            ],
          });
        }
        if (request.method == 'POST' && path.endsWith('/orders')) {
          bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          if (lostAnswer && bodies.length == 1) {
            return http.Response('{}', 503);
          }
          return _ok(_order());
        }
        if (path.endsWith('/orders')) return _ok({'items': []});
        return _ok(_order());
      }),
    )..accessToken = 'token',
  );
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  );
  addTearDown(session.dispose);
  final carts = MockCartRepository();
  final cart = CartController(cart: carts, pricing: _Pricing(total));
  await tester.runAsync(() async {
    await session.loadZones();
    await session.loadAddresses();
    await carts.save([slotCartItem()]);
    await cart.init();
    cart.setDeliveryContext(
      'k',
      available: true,
      zoneId: session.selectedAddress!.zoneId,
    );
    await cart.setAddress(session.selectedAddress!);
  });
  expect(cart.readyToPay, isTrue);
  final router = GoRouter(
    initialLocation: AppRoutes.payment,
    routes: [
      GoRoute(
        path: AppRoutes.payment,
        builder: (_, state) =>
            ServerPaymentPage(orderId: state.uri.queryParameters['commande']),
      ),
      GoRoute(
        path: '${AppRoutes.tracking}/:id',
        builder: (_, state) => Text('suivi ${state.pathParameters['id']}'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<OrderRepository>.value(value: repository),
        ChangeNotifierProvider(create: (_) => cart),
        ChangeNotifierProvider.value(value: session),
        ChangeNotifierProvider(create: (_) => OrderController(repository)),
      ],
      child: MaterialApp.router(theme: lightTheme, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return bodies;
}

void main() {
  testWidgets('0 F : aucun paiement demandé, commande confirmée puis suivi', (
    tester,
  ) async {
    final bodies = await _open(tester, 0);
    expect(find.byType(PaymentMethodPicker), findsNothing);
    expect(find.textContaining('SasPay'), findsNothing);
    expect(find.text('Rien à payer'), findsOneWidget);
    await tester.tap(find.text('Confirmer ma commande'));
    await tester.pumpAndSettle();
    expect(bodies.single['paymentMethod'], 'free');
    expect(find.text('suivi order-1'), findsOneWidget);
  });

  testWidgets('0 F, réponse perdue : la même demande est rejouée', (
    tester,
  ) async {
    final bodies = await _open(tester, 0, lostAnswer: true);
    await tester.tap(find.text('Confirmer ma commande'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vérifier la création'));
    await tester.pumpAndSettle();
    expect(bodies, hasLength(2));
    expect(bodies.last, bodies.first);
    expect(find.text('suivi order-1'), findsOneWidget);
  });

  testWidgets('150 F : le paiement en ligne reste expliqué comme trop petit', (
    tester,
  ) async {
    await _open(tester, 150);
    expect(find.text('Confirmer ma commande'), findsNothing);
    await tester.tap(find.text('Carte bancaire'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('choisis le paiement à la livraison'),
      findsOneWidget,
    );
  });

  test('libellés d’une commande à 0 F', () async {
    Future<CustomerOrder> read(Map<String, dynamic> body) async =>
        (await HttpOrderRepository(
          HttpApiClient(
            baseUrl: 'https://api.example.test/api/v1',
            client: MockClient((_) async => _ok(body)),
          )..accessToken = 'token',
        ).fetchOrder('order-1'))!;
    final paid = await read(_order());
    expect(paid.paymentMethodLabel, 'Offert');
    expect(paid.paymentStatusLabel, 'Rien à payer');
    final cancelled = await read(
      _order(status: 'CANCELED', paymentStatus: 'REFUNDED'),
    );
    expect(cancelled.paymentStatusLabel, 'Annulée, rien à rembourser');
  });
}
