import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';

import 'fixtures/mock_repositories.dart';

Product _dish() => Product(
  id: 'p1',
  name: 'Placali',
  kitchenId: 'k1',
  shortDescription: '',
  description: '',
  categoryId: 'c',
  basePrice: 3500,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

CartItem _line() => CartItem.fromBuilder(
  id: 'line-1',
  product: _dish(),
  variant: null,
  modifiers: const [],
  quantity: 1,
);

/// A server quote as a phone with a wrong clock would see it.
class _SkewedPrices extends MockPricingRepository {
  _SkewedPrices({required this.expiresAt, required this.validFor});
  final DateTime expiresAt;
  final Duration validFor;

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
    quoteId: 'quote-1',
    expiresAt: expiresAt,
    validFor: validFor,
    subtotal: 3500,
    deliveryFee: 0,
    serviceFee: 0,
  );
}

Future<CartController> _cartWith(_SkewedPrices prices) async {
  final cart = CartController(cart: MockCartRepository(), pricing: prices);
  await cart.init();
  cart.setDeliveryContext('k1', available: true, zoneId: 'z1');
  await cart.addItem(_line());
  await cart.refreshQuote();
  return cart;
}

void main() {
  group('quote validity ignores the phone clock', () {
    test('a fresh quote stays payable on a phone that runs ahead', () async {
      // Phone 1 h ahead: by its clock the server expiry is already past.
      final cart = await _cartWith(
        _SkewedPrices(
          expiresAt: DateTime.now().subtract(const Duration(hours: 1)),
          validFor: const Duration(minutes: 10),
        ),
      );
      expect(cart.quoteError, isNull);
      expect(cart.readyToPay, isTrue);
      cart.dispose();
    });

    test('an expired quote is refused on a phone that runs behind', () async {
      // Phone 1 h behind: by its clock the expiry is far away, but the
      // server only grants a few seconds (less than the safety margin).
      final cart = await _cartWith(
        _SkewedPrices(
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
          validFor: const Duration(seconds: 5),
        ),
      );
      expect(cart.quoteError, CartController.quoteExpiredMessage);
      expect(cart.readyToPay, isFalse);
      cart.dispose();
    });

    test(
      'the validity is read from the server createdAt and expiresAt',
      () async {
        final api = HttpApiClient(
          baseUrl: 'https://api.test',
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({
                'id': 'quote-1',
                'createdAt': '2020-01-01T00:00:00.000Z',
                'expiresAt': '2020-01-01T00:10:00.000Z',
                'subtotal': 3500,
                'deliveryFee': 0,
                'serviceFee': 0,
                'discount': 0,
                'total': 3500,
              }),
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        )..accessToken = 'token';
        final quote = await HttpPricingRepository(api)
            .quote(items: [_line()], zone: null, addressId: 'address-1');
        expect(quote.validFor, const Duration(minutes: 10));
      },
    );
  });

  test('server dates are shown in the phone time zone', () {
    final utc = DateTime.utc(2026, 11, 10, 12, 30);
    final local = utc.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(
      Formatters.dateTime(utc),
      '${two(local.day)}/${two(local.month)}/${local.year} à '
      '${two(local.hour)}h${two(local.minute)}',
    );
    expect(Formatters.time(utc), '${two(local.hour)}h${two(local.minute)}');
  });

  test('clearing address instructions sends an empty value', () async {
    Map<String, dynamic>? sent;
    final api = HttpApiClient(
      baseUrl: 'https://api.test',
      client: MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': '11111111-1111-1111-1111-111111111111',
            'zoneId': 'z1',
            'label': 'Maison',
            'line1': 'Rue 1',
            'district': 'Centre',
            'city': 'Lomé',
            'instructions': null,
            'isDefault': true,
            'createdAt': '2026-01-01T00:00:00.000Z',
            'updatedAt': '2026-01-01T00:00:00.000Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    )..accessToken = 'token';
    await HttpDeliveryRepository(api).upsertAddress(
      Address(
        id: '11111111-1111-1111-1111-111111111111',
        userId: 'u1',
        label: 'Maison',
        line1: 'Rue 1',
        district: 'Centre',
        city: 'Lomé',
        zoneId: 'z1',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    );
    expect(sent!.containsKey('instructions'), isTrue);
    expect(sent!['instructions'], '');
  });
}
