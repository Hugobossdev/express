import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

void main() {
  test('quote sends UTC requested time and general instructions separately from item notes', () async {
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['requestedTime'], '2026-11-01T12:00:00.000Z');
        expect(body['instructions'], 'Portail bleu');
        expect(body['items'][0]['note'], 'Sans sel');
        return http.Response(
          jsonEncode({'id': 'quote', 'subtotal': 1000}),
          200,
        );
      }),
    );
    api.setTokens({'accessToken': 'test', 'refreshToken': 'test'});
    final item = CartItem.fromBuilder(
      id: 'item',
      product: DemoCatalog.products().first,
      variant: null,
      modifiers: [],
      quantity: 1,
      note: 'Sans sel',
    );
    final quote = await HttpPricingRepository(api).quote(
      items: [item],
      zone: null,
      addressId: 'address',
      requestedTime: DateTime.parse('2026-11-01T13:00:00+01:00'),
      instructions: ' Portail bleu ',
    );
    expect(quote.quoteId, 'quote');
  });

  test(
    'reorder calls the authoritative endpoint with an idempotency key',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/orders/order-id/reorder');
          expect(request.method, 'POST');
          expect(
            request.headers['Idempotency-Key'] ??
                request.headers['idempotency-key'],
            isNotEmpty,
          );
          return http.Response('{}', 200);
        }),
      );
      api.setTokens({'accessToken': 'test', 'refreshToken': 'test'});
      await HttpOrderRepository(api).reorder('order-id');
    },
  );
}
