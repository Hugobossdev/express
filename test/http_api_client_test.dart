import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

void main() {
  for (final status in [409, 429]) {
    test('preserves security quota message for HTTP $status', () async {
      const message = 'Payez ou annulez une commande en attente.';
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {
                'code': status == 409 ? 'UNPAID_ORDER_LIMIT' : 'RATE_LIMITED',
                'message': message,
              },
            }),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      await expectLater(
        api.get('/orders'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', status)
              .having((e) => e.message, 'message', message),
        ),
      );
    });
  }

  test('A response body stream failure becomes a readable API error', () async {
    final api = HttpApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient.streaming(
        (request, _) async => http.StreamedResponse(
          Stream<List<int>>.error(http.ClientException('connection reset')),
          200,
        ),
      ),
    );
    await expectLater(
      api.get('/public/catalog'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('indisponible'),
        ),
      ),
    );
  });
}
