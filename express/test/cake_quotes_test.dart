import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cake_quotes_controller.dart';

final quote = CakeQuote(
  'id',
  'Gâteau',
  'Fleurs',
  'OFFERED',
  2,
  DateTime.utc(2030),
  45000,
  '30 parts',
  DateTime.utc(2029),
  false,
);

class FakeQuotes extends CakeQuotesRepository {
  final keys = <String>[];
  final bodies = <Map<String, dynamic>>[];
  Completer<({List<CakeQuote> items, bool hasMore})>? delayed;
  bool fail = false;
  @override
  Future<({List<CakeQuote> items, bool hasMore})> list(int page) async =>
      delayed != null ? delayed!.future : (items: [quote], hasMore: page == 1);
  @override
  Future<void> create(Map<String, dynamic> body, String key) async {
    keys.add(key);
    bodies.add(body);
    if (fail) throw TimeoutException('lost response');
  }

  @override
  Future<void> accept(CakeQuote quote, String key) async {
    keys.add(key);
    if (fail) throw const ApiException('Devis expiré', statusCode: 409);
  }
}

void main() {
  test(
    'uncertain request retains exact key and payload; cannot replace it',
    () async {
      final repo = FakeQuotes()..fail = true;
      final c = CakeQuotesController(repo);
      final body = <String, dynamic>{'description': 'Fleurs'};
      await c.submit(body);
      body['description'] = 'Changed';
      expect(c.pending, true);
      await c.submit({'description': 'Other'});
      expect(repo.keys.length, 1);
      repo.fail = false;
      await c.retry();
      expect(repo.keys[1], repo.keys[0]);
      expect(repo.bodies[1]['description'], 'Fleurs');
      expect(c.pending, false);
      expect(c.items.single.amount, 45000);
      c.dispose();
    },
  );
  test(
    'late response after account reset cannot restore private proposals',
    () async {
      final repo = FakeQuotes()..delayed = Completer();
      final c = CakeQuotesController(repo);
      final request = c.load();
      c.reset();
      repo.delayed!.complete((items: [quote], hasMore: false));
      await request;
      expect(c.items, isEmpty);
      expect(c.busy, false);
      c.dispose();
    },
  );
  test(
    'definite expired acceptance clears retry and preserves server error',
    () async {
      final repo = FakeQuotes()..fail = true;
      final c = CakeQuotesController(repo);
      await c.accept(quote);
      expect(c.pending, false);
      expect(c.error, 'Devis expiré');
      c.dispose();
    },
  );
  test('pagination follows the server and can return to first page', () async {
    final c = CakeQuotesController(FakeQuotes());
    await c.load();
    expect(c.hasMore, true);
    await c.load(targetPage: 2);
    expect(c.hasMore, false);
    expect(c.page, 2);
    await c.load();
    expect(c.page, 1);
    c.dispose();
  });
  test(
    'HTTP acceptance sends version and idempotency key, never amount',
    () async {
      final seen = <http.Request>[];
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1/',
        client: MockClient((request) async {
          seen.add(request);
          return http.Response(
            jsonEncode({'ok': true, 'data': {}}),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      api.setTokens({
        'accessToken': 'test-access',
        'refreshToken': 'test-refresh',
      });
      await HttpCakeQuotesRepository(api).accept(quote, 'same-key');
      expect(seen.single.url.path, '/api/v1/cake-quotes/id/accept');
      expect(jsonDecode(seen.single.body), {'expectedVersion': 2});
      expect(seen.single.headers['Idempotency-Key'], 'same-key');
    },
  );
  test('checkout sends only owned address and reviewed version and uses server totals', () async {
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        expect(r.url.path, '/api/v1/cake-quotes/id/checkout');
        expect(jsonDecode(r.body), {
          'addressId': 'address',
          'expectedVersion': 2,
        });
        expect(r.headers['Idempotency-Key'], 'checkout-key');
        return http.Response(
          jsonEncode({
            'data': {
              'id': 'server-quote',
              'subtotal': 45000,
              'deliveryFee': 500,
              'total': 45500,
              'terms': '30 parts',
              'allergens': ['Lait'],
            },
          }),
          201,
        );
      }),
    );
    api.setTokens({'accessToken': 'test', 'refreshToken': 'test'});
    final result = await HttpCakeQuotesRepository(api)
        .checkout(quote, 'address', 'checkout-key');
    expect(result.total, 45500);
    expect(result.allergens, ['Lait']);
  });
  test('private image upload sends no bearer to storage and stops completion after account switch', () async {
    var complete = false;
    late HttpApiClient api;
    api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.url.path.endsWith('/complete')) complete = true;
        return http.Response(
          jsonEncode({
            'data': {
              'fileId': 'file',
              'uploadUrl': 'https://storage.test/upload',
            },
          }),
          201,
        );
      }),
    );
    api.setTokens({'accessToken': 'test', 'refreshToken': 'test'});
    final repo = HttpCakeQuotesRepository(
      api,
      uploadClient: MockClient((r) async {
        expect(
          r.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')),
        );
        expect(r.headers['Content-Type'], 'image/png');
        api.setTokens({'accessToken': 'other', 'refreshToken': 'other'});
        return http.Response('', 200);
      }),
    );
    await expectLater(
      repo.uploadImage(
        'q',
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      ),
      throwsA(isA<ApiException>()),
    );
    expect(complete, false);
  });
  test(
    'images reject active formats, oversize and non-private transport links',
    () {
      expect(
        () => cakeImageType(Uint8List.fromList(utf8.encode('<svg/>'))),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => cakeImageType(Uint8List(5242881)),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => privateCakeUri('http://external.test/image'),
        throwsA(isA<ApiException>()),
      );
      expect(
        () => privateCakeUri('https://user:password@external.test/image'),
        throwsA(isA<ApiException>()),
      );
      expect(privateCakeUri('https://storage.test/signed').scheme, 'https');
    },
  );
  test(
    'order delegates the server quote to the shared checkout recovery path',
    () async {
      String? submitted;
      final repo = HttpCakeQuotesRepository(
        HttpApiClient(baseUrl: 'https://example.test'),
        createOrder: (id) async {
          submitted = id;
          throw StateError('shared path');
        },
      );
      await expectLater(
        repo.order(CakeCheckout('authoritative-id', 1, 1, 2, [], '')),
        throwsStateError,
      );
      expect(submitted, 'authoritative-id');
    },
  );
}
