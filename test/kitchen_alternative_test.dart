import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/availability.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/mock_repositories.dart';
import 'fixtures/slots.dart';
import 'slot_availability_test.dart' show address;

final _full = DateTime.utc(2026, 12, 29, 13);

/// La cuisine de l’adresse (k) refuse 13:00 ; Cuisine B (k2) l’accepte.
class _TwoKitchens extends MockPricingRepository {
  final asked = <({DateTime? time, String? coupon})>[];
  final quoted = <({String? kitchen, DateTime? time, String product})>[];
  ApiException? refusedByB;
  bool asapRefused = false;

  @override
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  }) async {
    asked.add((time: requestedTime, coupon: couponCode));
    return slotAvailability(
      full: {'13:00'},
      asapReason: asapRefused ? 'SLOT_FULL' : null,
      alternative: requestedTime == _full
          ? alternativeJson(start: '13:00')
          : asapRefused && requestedTime == null
          ? alternativeJson()
          : null,
    );
  }

  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) async {
    quoted.add((
      kitchen: kitchenId,
      time: requestedTime,
      product: items.single.productId,
    ));
    if (kitchenId == null && requestedTime == _full) {
      throw const ApiException('Complet', statusCode: 409, code: 'SLOT_FULL');
    }
    if (kitchenId != null && refusedByB != null) throw refusedByB!;
    final line = items.single.toJson();
    return PriceQuote(
      subtotal: kitchenId == null ? 1000 : 1400,
      deliveryFee: kitchenId == null ? 500 : 700,
      serviceFee: 0,
      quoteId: 'q-${kitchenId ?? 'k'}',
      validFor: const Duration(minutes: 10),
      items: [
        CartItem.fromJson(
          kitchenId == null
              ? line
              : {
                  ...line,
                  'productId': 'p2',
                  'kitchenId': kitchenId,
                  'unitBasePrice': 1400,
                },
        ),
      ],
    );
  }
}

Future<(CartController, _TwoKitchens)> _ready({
  bool asapRefused = false,
}) async {
  final pricing = _TwoKitchens()..asapRefused = asapRefused;
  final repo = MockCartRepository();
  await repo.save([slotCartItem()]);
  final cart = CartController(cart: repo, pricing: pricing);
  addTearDown(cart.dispose);
  await cart.init();
  cart.setDeliveryContext('k', available: true, zoneId: 'z');
  await cart.setAddress(address('a'));
  await cart.loadAvailability();
  return (cart, pricing);
}

Future<void> _pump(
  WidgetTester tester,
  CartController cart, {
  Size size = const Size(390, 2400),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: cart,
          builder: (_, _) => ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              SlotPicker(cart: cart, choosing: true, onChoosing: (_) {}),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'accepter : devis chez B, panier intact et jamais incompatible',
    () async {
      final (cart, pricing) = await _ready();
      expect(cart.alternative, isNull);
      await cart.loadAvailability(wanted: cart.availability!.slots.first);
      expect(pricing.asked.last.time, _full);
      // Rien n’est imposé : la commande en cours ne change pas.
      expect(cart.slot, isNull);
      expect(cart.accepted, isNull);
      await cart.acceptAlternative();
      expect(pricing.quoted.last, (kitchen: 'k2', time: _full, product: 'p'));
      expect(cart.accepted!.kitchenName, 'Cuisine B');
      expect(cart.requestedTime, _full);
      expect(cart.quote.total, 2100);
      expect(cart.readyToPay, true);
      expect(cart.hasIncompatibleItems, false);
      expect(cart.items.single.productId, 'p');
      // Les prix affichés sont ceux du devis.
      expect(cart.quotedItems.single.lineTotal, 1400);
      expect(cart.allergenWarnings, {'arachide'});
      // Un nouveau devis reste chez B, avec les plats du panier.
      await cart.refreshQuote();
      expect(pricing.quoted.last, (kitchen: 'k2', time: _full, product: 'p'));
      // Après la commande, les lignes quittent le panier.
      await cart.consumeCreatedOrder(
        'order',
        cart.items.map(OrderItem.fromCartItem).toList(),
      );
      expect(cart.isEmpty, true);
      expect(cart.accepted, isNull);
    },
  );

  test(
    'garder sa cuisine, changer de plage, de panier ou d’adresse annule',
    () async {
      final cancels = <Future<void> Function(CartController)>[
        (cart) => cart.keepKitchen(),
        (cart) => cart.setSlot(cart.availability!.slots.last),
        (cart) => cart.updateQuantity('line', 2),
        (cart) => cart.setAddress(address('b')),
      ];
      for (final cancel in cancels) {
        final (cart, pricing) = await _ready();
        await cart.loadAvailability(wanted: cart.availability!.slots.first);
        await cart.acceptAlternative();
        await cancel(cart);
        expect(cart.accepted, isNull);
        expect(pricing.quoted.last.kitchen, isNull);
        expect(cart.items.single.productId, 'p');
      }
    },
  );

  test(
    'refusée par B au dernier moment : retour à la cuisine de l’adresse',
    () async {
      final (cart, pricing) = await _ready();
      await cart.loadAvailability(wanted: cart.availability!.slots.first);
      pricing.refusedByB = const ApiException(
        'Complet',
        statusCode: 409,
        code: 'SLOT_FULL',
      );
      await cart.acceptAlternative();
      expect(cart.accepted, isNull);
      expect(cart.readyToPay, false);
      expect(cart.quoteError, contains('Ce créneau vient d’être pris'));
      expect(cart.availability, isNull);
    },
  );

  test('« dès que possible » chez B et code promotionnel transmis', () async {
    final (cart, pricing) = await _ready(asapRefused: true);
    expect(cart.alternative!.slot, isNull);
    await cart.acceptAlternative();
    expect(pricing.quoted.last, (kitchen: 'k2', time: null, product: 'p'));
    expect(SlotPicker.missing(cart, true), false);
    cart.coupon = const Coupon(code: 'MOINS', label: '', discount: 0);
    await cart.loadAvailability();
    expect(pricing.asked.last.coupon, 'MOINS');
  });

  test('requêtes envoyées : horaire, code et cuisine acceptée', () async {
    final sent = <String, Map<String, dynamic>>{};
    final api = HttpApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((r) async {
        sent[r.url.path] = jsonDecode(r.body) as Map<String, dynamic>;
        return http.Response.bytes(
          utf8.encode(jsonEncode({'data': availabilityJson()})),
          200,
        );
      }),
    )..accessToken = 'token';
    final repo = HttpPricingRepository(api);
    await repo.availability(
      items: [slotCartItem()],
      addressId: 'a',
      requestedTime: _full,
      couponCode: 'MOINS',
    );
    expect(sent['/checkout/availability'], containsPair('couponCode', 'MOINS'));
    expect(
      sent['/checkout/availability'],
      containsPair('requestedTime', '2026-12-29T13:00:00.000Z'),
    );
    await expectLater(
      repo.quote(
        items: [slotCartItem()],
        zone: null,
        addressId: 'a',
        kitchenId: 'k2',
      ),
      throwsA(anything),
    );
    expect(sent['/checkout/quotes'], containsPair('kitchenId', 'k2'));
  });

  testWidgets('carte : écarts, refus puis accord', (tester) async {
    final (cart, _) = (await tester.runAsync(_ready))!;
    await _pump(tester, cart);
    await _tap(tester, 'Complet');
    expect(find.text('Cuisine B peut te livrer'), findsOneWidget);
    expect(
      find.text('Aujourd’hui, mardi 29 décembre, 13:00 – 13:30'),
      findsOneWidget,
    );
    expect(find.textContaining('(+ 400'), findsOneWidget);
    expect(find.textContaining('(+ 200'), findsOneWidget);
    expect(find.text('Allergènes chez Cuisine B : arachide'), findsOneWidget);
    await _tap(tester, 'Garder ma cuisine');
    expect(find.text('Cuisine B peut te livrer'), findsNothing);
    expect(cart.accepted, isNull);
    await _tap(tester, 'Complet');
    await _tap(tester, 'Accepter ce nouveau total');
    expect(find.text('Préparé par Cuisine B'), findsOneWidget);
    expect(find.text('Allergènes chez Cuisine B : arachide'), findsOneWidget);
    expect(find.text('Dès que possible'), findsNothing);
    await _tap(tester, 'Garder ma cuisine');
    expect(find.text('Dès que possible'), findsOneWidget);
    // Flutter 3.47 refuse une minuterie encore armée : le devis expire.
    await tester.pump(const Duration(minutes: 10));
  });

  testWidgets('plage pleine sans autre cuisine : dit clairement', (
    tester,
  ) async {
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    addTearDown(cart.dispose);
    cart.availability = slotAvailability(full: {'13:00'});
    cart.wanted = cart.availability!.slots.first;
    await _pump(tester, cart);
    expect(
      find.text('13:00 – 13:30 est complet. Choisis un autre horaire.'),
      findsOneWidget,
    );
  });

  testWidgets('320 px, texte à 200 % : carte sans débordement', (tester) async {
    final (cart, _) = (await tester.runAsync(() => _ready(asapRefused: true)))!;
    await _pump(tester, cart, size: const Size(320, 4000), scale: 2);
    expect(find.text('Accepter ce nouveau total'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
