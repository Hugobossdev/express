import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/availability.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';

import 'fixtures/mock_repositories.dart';
import 'fixtures/slots.dart';

/// Prix et disponibilités pilotés par le test.
class SlotPricing extends MockPricingRepository {
  final availabilityCalls =
      <
        ({
          String addressId,
          String? date,
          Completer<DeliveryAvailability> reply,
        })
      >[];
  final quotedTimes = <DateTime?>[];
  ApiException? refusal;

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
    quotedTimes.add(requestedTime);
    if (refusal != null) throw refusal!;
    return PriceQuote(
      subtotal: 1000,
      deliveryFee: 500,
      serviceFee: 0,
      quoteId: 'q',
      validFor: const Duration(minutes: 10),
    );
  }

  @override
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  }) {
    final reply = Completer<DeliveryAvailability>();
    availabilityCalls.add((addressId: addressId, date: date, reply: reply));
    return reply.future;
  }
}

Address address(String id) => Address(
  id: id,
  userId: 'u',
  label: 'Maison',
  line1: 'Rue 1',
  district: 'Plateau',
  city: 'Abidjan',
  zoneId: 'z',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

Future<(CartController, SlotPricing)> ready() async {
  final pricing = SlotPricing();
  final repo = MockCartRepository();
  await repo.save([slotCartItem()]);
  final cart = CartController(cart: repo, pricing: pricing);
  addTearDown(cart.dispose);
  await cart.init();
  await cart.setAddress(address('a'));
  return (cart, pricing);
}

void main() {
  test('la réponse du serveur est lue avec les heures de la cuisine', () {
    final a = DeliveryAvailability.fromJson(
      availabilityJson(full: {'13:00'}, nextDate: '2026-12-31'),
    );
    expect(a.asapAvailable, true);
    expect(a.asapTime, '12:50');
    expect(a.slots.first.label, '13:00 – 13:30');
    expect(a.slots.first.full, true);
    expect(a.slots.first.startsAt, DateTime.utc(2026, 12, 29, 13));
    expect(a.nextDate, '2026-12-31');
    expect(a.dayLabel(a.date), 'Aujourd’hui, mardi 29 décembre');
    expect(a.dayLabel('2026-12-30'), 'Demain, mercredi 30 décembre');
    expect(a.dayLabel('2027-01-01'), 'Vendredi 1er janvier');
    expect(a.hasRoom, true);
    expect(
      () => DeliveryAvailability.fromJson({'slots': []}),
      throwsFormatException,
    );
  });

  test('un panier impossible à servir porte une raison en français', () {
    final a = DeliveryAvailability.fromJson(
      availabilityJson(
        slots: const [],
        blocked: {'code': 'KITCHEN_FULL', 'message': 'Kitchen at capacity'},
      ),
    );
    expect(a.blockedMessage, startsWith('La cuisine est complète'));
  });

  test(
    'devis et disponibilité envoient une plage, jamais une heure libre',
    () async {
      final bodies = <String, Map<String, dynamic>>{};
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        client: MockClient((r) async {
          bodies[r.url.path] = jsonDecode(r.body) as Map<String, dynamic>;
          final data = r.url.path.endsWith('/availability')
              ? availabilityJson()
              : {
                  'id': 'q',
                  'subtotal': 1000,
                  'deliveryFee': 0,
                  'serviceFee': 0,
                  'discount': 0,
                  'total': 1000,
                  'expiresAt': '2026-12-29T12:10:00Z',
                };
          return http.Response(jsonEncode({'data': data}), 200);
        }),
      )..accessToken = 'token';
      final repo = HttpPricingRepository(api);
      await repo.quote(
        items: [slotCartItem()],
        zone: null,
        addressId: 'a',
        requestedTime: DateTime.utc(2026, 12, 29, 13),
      );
      final quote = bodies.entries.firstWhere((e) => e.key.endsWith('/quotes'));
      expect(quote.value['requestedTime'], '2026-12-29T13:00:00.000Z');
      expect(quote.value['slot'], true);
      await repo.quote(items: [slotCartItem()], zone: null, addressId: 'a');
      expect(
        bodies.entries.firstWhere((e) => e.key.endsWith('/quotes')).value,
        isNot(contains('slot')),
      );
      final result = await repo.availability(
        items: [slotCartItem()],
        addressId: 'a',
        date: '2026-12-29',
      );
      expect(result.slots, isNotEmpty);
      final sent = bodies.entries.firstWhere(
        (e) => e.key.endsWith('/availability'),
      );
      expect(sent.value['date'], '2026-12-29');
      expect(sent.value['addressId'], 'a');
      expect(sent.value['items'], hasLength(1));
    },
  );

  test(
    'une réponse arrivée après un changement d’adresse est ignorée',
    () async {
      final (cart, pricing) = await ready();
      unawaited(cart.loadAvailability());
      expect(cart.availabilityLoading, true);
      await cart.setAddress(address('b'));
      expect(cart.availabilityLoading, false);
      unawaited(cart.loadAvailability(date: '2026-12-30'));
      pricing.availabilityCalls[1].reply.complete(slotAvailability());
      await pumpEventQueue();
      final current = cart.availability;
      expect(current, isNotNull);
      pricing.availabilityCalls[0].reply.complete(
        slotAvailability(full: {'13:00'}),
      );
      await pumpEventQueue();
      expect(cart.availability, same(current));
      expect(pricing.availabilityCalls.map((c) => c.addressId), ['a', 'b']);
      expect(pricing.availabilityCalls.last.date, '2026-12-30');
    },
  );

  test(
    'changer d’adresse efface la plage ; confirmer la même la garde',
    () async {
      final (cart, pricing) = await ready();
      final slot = slotAvailability().slots.first;
      await cart.setSlot(slot);
      expect(cart.requestedTime, slot.startsAt);
      expect(pricing.quotedTimes.last, slot.startsAt);
      expect(cart.deliverySlot, '29/12/2026, 13:00 – 13:30');
      await cart.setAddress(address('a'));
      expect(cart.slot, slot);
      await cart.setAddress(address('b'));
      expect(cart.slot, isNull);
      expect(pricing.quotedTimes.last, isNull);
      expect(cart.deliverySlot, 'Dès que possible');
    },
  );

  test('créneau pris entre-temps : panier gardé, plages à relire', () async {
    final (cart, pricing) = await ready();
    unawaited(cart.loadAvailability());
    pricing.availabilityCalls.single.reply.complete(slotAvailability());
    await pumpEventQueue();
    pricing.refusal = const ApiException(
      'Ce créneau est complet.',
      statusCode: 409,
      code: 'SLOT_FULL',
    );
    await cart.setSlot(cart.availability!.slots.first);
    expect(cart.availability, isNull);
    expect(cart.items, hasLength(1));
    expect(cart.readyToPay, false);
    expect(
      cart.quoteError,
      'Ce créneau vient d’être pris. Ton panier est conservé : choisis un autre horaire.',
    );
  });

  test('créneau devenu trop proche : plages à relire', () async {
    final (cart, pricing) = await ready();
    unawaited(cart.loadAvailability());
    pricing.availabilityCalls.single.reply.complete(slotAvailability());
    await pumpEventQueue();
    pricing.refusal = const ApiException(
      'Requested time must allow',
      statusCode: 400,
      code: 'SLOT_TOO_SOON',
    );
    await cart.setSlot(cart.availability!.slots.first);
    expect(cart.availability, isNull);
    expect(cart.quoteError, contains('trop proche'));
  });

  test('échec réseau : message et nouvel essai possible', () async {
    final (cart, pricing) = await ready();
    unawaited(cart.loadAvailability());
    pricing.availabilityCalls.single.reply.completeError(
      const ApiException('Réseau indisponible.'),
    );
    await pumpEventQueue();
    expect(cart.availabilityError, 'Réseau indisponible.');
    expect(cart.availabilityLoading, false);
    unawaited(cart.loadAvailability());
    expect(cart.availabilityError, isNull);
  });
}
