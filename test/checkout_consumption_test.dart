import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';

import 'corrections_test.dart' as f;

void main() {
  test('consumed cart response loss retries once and preserves subsequent quantities and additions', () async {
    final original = f.item('line').copyWith(quantity: 2),
        added = f.item('added');
    final rows = [original.toJson(), added.toJson()];
    final writes = <http.Request>[];
    final api = HttpApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        if (request.method == 'GET') {
          return f.ok({'items': rows, 'updatedAt': 'v1'});
        }
        writes.add(request);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final saved = [
          for (final line in body['items'] as List)
            {
              ...rows.firstWhere((r) => r['id'] == line['id']),
              'quantity': line['quantity'],
            },
        ];
        if (writes.length == 1) return http.Response('{}', 503);
        return f.ok({'items': saved, 'updatedAt': 'v2'});
      }),
    )..accessToken = 'token';
    final cart = CartController(
      cart: HttpCartRepository(api),
      pricing: f.Prices(),
    );
    await cart.init();
    final consumed = [OrderItem.fromCartItem(original.copyWith(quantity: 1))];
    await expectLater(
      cart.consumeCreatedOrder('order-1', consumed),
      throwsA(isA<ApiException>()),
    );
    expect(cart.hasPendingMutation, true);
    expect(cart.items.first.quantity, 2);
    await cart.retryPending();
    await cart.consumeCreatedOrder('order-1', consumed);
    expect(writes.length, 2);
    expect(writes[0].body, writes[1].body);
    expect(
      writes[0].headers['Idempotency-Key'],
      writes[1].headers['Idempotency-Key'],
    );
    expect(cart.items.first.quantity, 1);
    expect(cart.items.last.id, 'added');
    expect(cart.hasPendingMutation, false);
    cart.dispose();
  });

  test('identity change discards frozen creation and a late response cannot overwrite the next account', () async {
    final replies = <Completer<http.Response>>[];
    final api = HttpApiClient(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/payment-options')) {
          return f.ok({'provider': 'mock', 'mode': 'simulation'});
        }
        if (request.method == 'GET') {
          return f.ok({'id': 'draft', 'status': 'CREATED', 'items': []});
        }
        final reply = Completer<http.Response>();
        replies.add(reply);
        return reply.future;
      }),
    )..setTokens({'accessToken': 'account-a', 'refreshToken': 'refresh-a'});
    final repo = HttpOrderRepository(api);
    final draft = (await repo.fetchOrder('draft'))!;
    final first = repo.createOrder(draft, quoteId: 'quote-a');
    final firstResult = expectLater(first, throwsA(isA<ApiException>()));
    while (replies.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    api.setTokens({'accessToken': 'account-b', 'refreshToken': 'refresh-b'});
    repo.resetLocal();
    expect(repo.creationAttempt, isNull);
    final second = repo.createOrder(draft, quoteId: 'quote-b');
    while (replies.length < 2) {
      await Future<void>.delayed(Duration.zero);
    }
    replies.first.complete(
      f.ok({'id': 'order-a', 'status': 'CREATED', 'items': []}),
    );
    await firstResult;
    expect(repo.creationAttempt!.body['quoteId'], 'quote-b');
    await expectLater(repo.retryOrderCreation(), throwsA(isA<ApiException>()));
    replies.last.complete(
      f.ok({'id': 'order-b', 'status': 'CREATED', 'items': []}),
    );
    expect((await second).id, 'order-b');
    expect(repo.creationAttempt!.order!.id, 'order-b');
  });
}
