import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/address/address_map_picker.dart';
import 'package:miadounou/features/address/addresses_page.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';
import 'package:miadounou/features/checkout/checkout_page.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/mock_repositories.dart';

http.Response _ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);
HttpApiClient _api(Future<http.Response> Function(http.Request) handler) =>
    HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(handler),
    )..accessToken = 'token';

CartItem _line({List<RemovableIngredient> removals = const []}) => CartItem(
  id: 'line',
  productId: 'p1',
  productName: 'Riz',
  imageAsset: '',
  unitBasePrice: 199,
  quantity: 1,
  removals: removals,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

DeliveryZone _zone(String id, {bool open = true}) => DeliveryZone(
  id: id,
  name: 'Zone $id',
  city: 'Abidjan',
  served: open,
  deliveryFee: 500,
  etaMinutes: 25,
  kitchenId: open ? 'k' : null,
);

Address _address(String id, String zoneId, {String? label}) => Address(
  id: id,
  userId: 'u',
  label: label ?? 'Adresse $id',
  line1: 'Rue',
  district: 'Centre',
  city: 'Abidjan',
  zoneId: zoneId,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _Delivery extends MockDeliveryRepository {
  @override
  Future<List<DeliveryZone>> fetchZones() async => [
    _zone('fermee', open: false),
    _zone('za'),
    _zone('zb'),
  ];
  @override
  Future<List<Address>> fetchAddresses() async => [
    _address('a1', 'za'),
    _address('a2', 'zb'),
  ];
}

class _Places extends MapsRepository {
  @override
  Future<List<PlaceSuggestion>> search(String input, String token) async => [
    const PlaceSuggestion('place', 'Résultat'),
  ];
  @override
  Future<MapPlace> place(String id, String token) async =>
      const MapPlace(LatLng(5, -4), 'Rue de la carte', 'Abidjan', 'Carte');
  @override
  Future<MapCoverage> coverage(LatLng point) async =>
      const MapCoverage(true, ['za', 'zb']);
  @override
  Future<MapPlace> reverse(LatLng point) async => MapPlace(point, '', '', '');
  @override
  Future<DeliveryRoute?> route(String id) async => null;
}

void _phone(WidgetTester tester, [double height = 1400]) {
  tester.view.physicalSize = Size(390, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<SessionController> _session() async {
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: _Delivery(),
  );
  await session.loadZones();
  await session.loadAddresses();
  return session;
}

void main() {
  test('les refus du serveur sont expliqués en français', () {
    for (final message in [
      'Address not found',
      'Coupon invalid or exhausted',
      'Product unavailable',
      'Modifier unavailable or unknown',
      'Incompatible modifiers',
      'Invalid modifiers',
      'Invalid removals',
      'Requested time must allow preparation/delivery and be within 180 days',
      'Selection count invalid for sauce',
      'Variant unavailable or belongs to another product',
    ]) {
      expect(
        userErrorMessage(ApiException(message, statusCode: 409)),
        isNot(message),
        reason: message,
      );
    }
  });

  test('les zones où commander passent avant les autres', () async {
    final session = await _session();
    expect(session.allZones.map((z) => z.id), ['za', 'zb', 'fermee']);
    session.dispose();
  });

  test('une adresse renvoyée après une coupure garde la même clé', () async {
    final keys = <String?>[];
    final repo = HttpDeliveryRepository(
      _api((r) async {
        keys.add(r.headers['Idempotency-Key']);
        return keys.length == 1
            ? http.Response('{}', 503)
            : _ok({
                ..._address('saved', 'za').toJson(),
                'createdAt': '2026-01-01T00:00:00.000Z',
                'updatedAt': '2026-01-01T00:00:00.000Z',
              });
      }),
    );
    await expectLater(
      repo.upsertAddress(_address('addr_1', 'za', label: 'Maison')),
      throwsA(isA<ApiException>()),
    );
    await repo.upsertAddress(_address('addr_2', 'za', label: 'Maison'));
    await repo.upsertAddress(_address('addr_3', 'za', label: 'Maison'));
    expect(keys[0], keys[1]);
    // Answered: the same text sent again is a new address.
    expect(keys[2], isNot(keys[1]));
  });

  test('un article modifié après la tentative reste dans le panier', () async {
    final repo = MockCartRepository();
    await repo.save([_line()]);
    final cart = CartController(cart: repo, pricing: MockPricingRepository());
    addTearDown(cart.dispose);
    await cart.init();
    final ordered = cart.items.map(OrderItem.fromCartItem).toList();
    await cart.replaceItem(
      cart.items.single,
      _line(
        removals: const [RemovableIngredient(id: 'oignon', label: 'Oignon')],
      ),
    );
    await cart.consumeCreatedOrder('order', ordered);
    expect(cart.items.single.removals.single.id, 'oignon');
  });

  test('une création sans réponse survit à l’arrêt de l’application', () async {
    SharedPreferences.setMockInitialValues({});
    final sent = <http.Request>[];
    var up = false;
    final order = {
      'id': 'order-1',
      'status': 'CREATED',
      'paymentMethod': 'saspay',
      'paymentStatus': 'PENDING',
      'subtotal': 199,
      'deliveryFee': 0,
      'serviceFee': 0,
      'discount': 0,
    };
    HttpOrderRepository launch() => HttpOrderRepository(
      _api((r) async {
        if (r.url.path.endsWith('/payment-options')) {
          return _ok({'provider': 'mock', 'mode': 'simulation'});
        }
        if (r.method == 'GET') return _ok(order);
        sent.add(r);
        return up ? _ok(order) : http.Response('{}', 503);
      }),
    );
    final first = launch();
    final draft = (await first.fetchOrder('draft'))!;
    await expectLater(
      first.createOrder(draft, quoteId: 'quote', instructions: 'Sonner'),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);

    final restarted = launch()..resetLocal(signedIn: true);
    await Future<void>.delayed(Duration.zero);
    expect(restarted.creationAttempt, isNotNull);
    expect(restarted.creationAttempt!.order, isNull);
    up = true;
    expect((await restarted.retryOrderCreation()).id, 'order-1');
    expect(sent.last.body, sent.first.body);
    expect(
      sent.last.headers['Idempotency-Key'],
      sent.first.headers['Idempotency-Key'],
    );
    restarted.acknowledgeCartConsumption('order-1');
    await Future<void>.delayed(Duration.zero);
    final later = launch()..resetLocal(signedIn: true);
    await Future<void>.delayed(Duration.zero);
    expect(later.creationAttempt, isNull);
  });

  test('la déconnexion efface la création à vérifier', () async {
    SharedPreferences.setMockInitialValues({
      'order.creation': '{"key":"k","body":{"quoteId":"q"},"items":[]}',
    });
    final repo = HttpOrderRepository(_api((_) async => _ok({})))..resetLocal();
    await Future<void>.delayed(Duration.zero);
    repo.resetLocal(signedIn: true);
    await Future<void>.delayed(Duration.zero);
    expect(repo.creationAttempt, isNull);
  });

  testWidgets('la carte ne remplace pas ce qui a été écrit à la main', (
    tester,
  ) async {
    _phone(tester);
    final session = await _session();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          Provider<MapsRepository>.value(value: _Places()),
        ],
        child: MaterialApp(theme: lightTheme, home: const AddressEditPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Adresse'),
      'Résidence Akwaba, porte 4',
    );
    await tester.tap(find.text('Zone zb'));
    await tester.tap(find.text('Choisir sur la carte'));
    await tester.pumpAndSettle();
    final picker = find.byType(AddressMapPicker);
    await tester.enterText(
      find.descendant(of: picker, matching: find.byType(TextField)),
      'Rue',
    );
    await tester.pump(const Duration(milliseconds: 401));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Résultat'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: picker, matching: find.byType(ElevatedButton)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Résidence Akwaba, porte 4'), findsOneWidget);
    // Empty until then: the map helps.
    expect(find.text('Carte'), findsOneWidget);
    // The chosen zone covers the pin: it stays.
    expect(
      tester
          .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
          .groupValue,
      'zb',
    );
    await tester.pumpWidget(const SizedBox());
    session.dispose();
  });

  testWidgets('choisir une adresse depuis la commande y ramène', (
    tester,
  ) async {
    _phone(tester);
    final session = await _session();
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    await tester.runAsync(cart.init);
    final router = AppRouter.createRouter(initialLocation: AppRoutes.cart);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider.value(value: cart),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    router.push('${AppRoutes.addresses}?choix=1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adresse a2'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.byType(AddressesPage), findsNothing);
    expect(session.selectedAddress?.id, 'a2');
    expect(cart.addressId, 'a2');
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    cart.dispose();
    session.dispose();
  });

  testWidgets('sans devis du serveur, le total est dit indicatif', (
    tester,
  ) async {
    _phone(tester);
    final session = await _session();
    final repo = MockCartRepository();
    await repo.save([_line()]);
    final cart = CartController(cart: repo, pricing: MockPricingRepository());
    await tester.runAsync(cart.init);
    PriceQuote quote(String? id) => PriceQuote(
      quoteId: id,
      subtotal: 1500,
      deliveryFee: 0,
      serviceFee: 0,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
    Future<void> show(PriceQuote value) async {
      cart.quote = value;
      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider.value(value: session),
            ChangeNotifierProvider.value(value: cart),
          ],
          child: MaterialApp(theme: lightTheme, home: const CheckoutPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    await show(quote(null));
    expect(find.text('Total indicatif'), findsWidgets);
    expect(find.text('Total confirmé'), findsNothing);
    await show(quote('q'));
    expect(find.text('Total confirmé'), findsWidgets);
    expect(find.text('Total indicatif'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    cart.dispose();
    session.dispose();
  });

  Future<CartController> mountPayment(
    WidgetTester tester, {
    bool cash = false,
  }) async {
    _phone(tester);
    final api = _api(
      (r) async => _ok({
        'provider': 'saspay',
        'mode': 'redirect',
        'environment': 'live',
        'cashOnDelivery': cash,
        'minimumAmount': 200,
        'channels': [
          {
            'id': 'card',
            'label': 'Carte bancaire',
            'flow': 'redirect',
            'requiresPhone': false,
          },
        ],
      }),
    );
    final repo = MockCartRepository();
    await repo.save([_line()]);
    final cart = CartController(cart: repo, pricing: MockPricingRepository());
    await tester.runAsync(cart.init);
    cart.quote = PriceQuote(
      quoteId: 'q',
      subtotal: 199,
      deliveryFee: 0,
      serviceFee: 0,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<OrderRepository>.value(value: HttpOrderRepository(api)),
          ChangeNotifierProvider.value(value: cart),
        ],
        child: MaterialApp(theme: lightTheme, home: const ServerPaymentPage()),
      ),
    );
    await tester.pumpAndSettle();
    return cart;
  }

  VoidCallback? pay(WidgetTester tester) => tester
      .widget<ElevatedButton>(find.byKey(const ValueKey('pay-submit')))
      .onPressed;

  testWidgets('sous le minimum en ligne, la raison est dite avant de payer', (
    tester,
  ) async {
    final cart = await mountPayment(tester, cash: true);
    await tester.tap(find.text('Carte bancaire'));
    await tester.pumpAndSettle();
    expect(find.textContaining('200 FCFA'), findsOneWidget);
    expect(pay(tester), isNull);
    // Cash has no provider minimum.
    await tester.tap(find.textContaining('livraison').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('200 FCFA'), findsNothing);
    expect(pay(tester), isNotNull);
    cart.quote = PriceQuote(
      quoteId: 'q',
      subtotal: 200,
      deliveryFee: 0,
      serviceFee: 0,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
    );
    await tester.tap(find.text('Carte bancaire'));
    await tester.pumpAndSettle();
    expect(pay(tester), isNotNull);
    await tester.pumpWidget(const SizedBox());
    cart.dispose();
  });

  testWidgets('un devis expiré est expliqué et se recalcule sur place', (
    tester,
  ) async {
    final cart = await mountPayment(tester);
    cart.quoteError = CartController.quoteExpiredMessage;
    cart.notifyListeners();
    await tester.pumpAndSettle();
    expect(find.text(CartController.quoteExpiredMessage), findsOneWidget);
    await tester.tap(find.text('Recalculer le devis'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(cart.quoteError, isNull);
    await tester.pumpWidget(const SizedBox());
    cart.dispose();
  });

  testWidgets(
    'gâteau : un seul choix en bouton radio, erreur près du groupe fautif',
    (tester) async {
      _phone(tester, 700);
      final session = await _session();
      Map<String, dynamic> group(String id, String title, int min, int max) => {
        'id': id,
        'title': title,
        'selection': max == 1 ? 'single' : 'multiple',
        'min': min,
        'max': max,
        'options': [
          for (final n in [1, 2, 3])
            {
              'id': '$id-$n',
              'label': '$title $n',
              'priceDelta': 0,
              'available': true,
            },
        ],
      };
      final cake = {
        'id': 'meal',
        'name': 'Gâteau',
        'available': true,
        'modifierGroups': [
          group('parfum', 'Parfum', 1, 1),
          group('decor', 'Décor', 0, 3),
        ],
        'metadata': {
          'cakeBuilder': {'minimumLeadHours': 36},
        },
        'variants': [
          {'id': 'l', 'name': 'Grande', 'available': true, 'isDefault': true},
        ],
      };
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp(
            theme: lightTheme,
            home: CakeRequestPage(
              api: _api(
                (r) async => _ok(r.url.path.endsWith('/meal') ? cake : []),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state(find.byType(CakeRequestPage)) as dynamic;
      // ignore: avoid_dynamic_calls
      state.setState(() {
        // ignore: avoid_dynamic_calls
        state.products = [cake];
        // ignore: avoid_dynamic_calls
        state.selectProduct('meal');
        // A single mandatory choice is preselected: take it away.
        // ignore: avoid_dynamic_calls
        state.choices.selected.clear();
        // ignore: avoid_dynamic_calls
        state.addressId = 'a1';
      });
      await tester.pumpAndSettle();
      expect(find.byType(RadioListTile<String>), findsNWidgets(3));
      expect(find.byType(CheckboxListTile), findsNWidgets(3));
      await tester.ensureVisible(find.text('Envoyer la demande'));
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      final message = find.text('Choisis une option.');
      expect(message, findsOneWidget);
      final gap =
          tester.getTopLeft(message).dy -
          tester.getTopLeft(find.textContaining('Parfum ·')).dy;
      expect(gap, inInclusiveRange(0, 60));
      expect(tester.getTopLeft(message).dy, inInclusiveRange(0, 700));
      await tester.tap(find.text('Parfum 2'));
      await tester.pumpAndSettle();
      expect(find.text('Choisis une option.'), findsNothing);
      await tester.ensureVisible(find.text('Envoyer la demande'));
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(
        find.text('Choisis une date et une heure de livraison.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    },
  );
}
