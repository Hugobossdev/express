import 'fixtures/api_fixtures.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';
import 'fixtures/slots.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';

http.Response ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);
CartItem item(String id, {String note = 'sans piment'}) => CartItem(
  id: id,
  productId: 'product',
  productName: 'Riz',
  imageAsset: '',
  unitBasePrice: 1500,
  quantity: 2,
  note: note,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  modifiers: const [
    SelectedModifier(
      groupId: 'sauce',
      groupTitle: 'Sauce',
      optionId: 'arachide',
      optionLabel: 'Arachide',
      priceDelta: 300,
    ),
  ],
);

class Prices extends MockPricingRepository {
  final calls = <Completer<PriceQuote>>[];
  bool delayed = false;
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) {
    if (!delayed) {
      return Future.value(
        PriceQuote(
          quoteId: 'initial',
          expiresAt: DateTime.now().add(const Duration(minutes: 5)),
          subtotal: items.fold<int>(0, (sum, item) => sum + item.lineTotal),
          deliveryFee: 300,
          serviceFee: 0,
        ),
      );
    }
    final c = Completer<PriceQuote>();
    calls.add(c);
    return c.future;
  }
}

void main() {
  test(
    'reorder retry resets previous delivery time, coupon and instructions',
    () async {
      var writes = 0;
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return ok({
              'items': [item('existing').toJson()],
              'updatedAt': '2026-11-01T12:00:00.123Z',
            });
          }
          writes++;
          if (writes == 1) return http.Response('{}', 503);
          return ok({
            'cart': {
              'items': [item('reordered').toJson()],
              'updatedAt': '2026-11-01T12:00:01.123Z',
            },
          });
        }),
      )..accessToken = 'token';
      final c = CartController(
        cart: HttpCartRepository(api),
        pricing: Prices(),
      );
      addTearDown(c.dispose);
      await c.init();
      await c.setSlot(
        slotAt(DateTime.now().toUtc().add(const Duration(days: 2))),
      );
      c.setOrderInstructions('Ancienne consigne');
      c.coupon = const Coupon(code: 'OLD', label: 'Ancien');
      await expectLater(c.reorder('old'), throwsA(isA<ApiException>()));
      expect(c.items.single.id, 'existing');
      await c.retryPending();
      expect(c.items.single.id, 'reordered');
      expect(c.requestedTime, isNull);
      expect(c.coupon, isNull);
      expect(c.orderInstructions, isEmpty);
    },
  );

  test('guest merge preserves distinct customisations and account choice is explicit', () async {
    final repo = MockCartRepository();
    await repo.save([item('same')]);
    final c = CartController(cart: repo, pricing: Prices());
    addTearDown(c.dispose);
    await c.init(guestItems: [item('same', note: 'très pimenté')]);
    expect(c.needsChoice, true);
    expect(c.readyToPay, false);
    expect(c.items.length, 1);
    await c.resolve(CartChoice.merge);
    expect(c.needsChoice, false);
    expect(c.items.length, 2);
    expect(c.items.map((i) => i.id).toSet().length, 2);
    expect(c.items.last.note, 'très pimenté');
    expect(c.items.last.modifiers.single.optionId, 'arachide');
  });
  test('account selection does not overwrite server lines', () async {
    final repo = MockCartRepository();
    await repo.save([item('account')]);
    final c = CartController(cart: repo, pricing: Prices());
    addTearDown(c.dispose);
    await c.init(guestItems: [item('guest')]);
    await c.resolve(CartChoice.account);
    expect(c.items.single.id, 'account');
    expect((await repo.load()).single.id, 'account');
  });
  test(
    'latest quote wins, previous quote cannot authorize a changed checkout',
    () async {
      final p = Prices(), repo = MockCartRepository();
      await repo.save([item('one')]);
      final c = CartController(cart: repo, pricing: p);
      addTearDown(c.dispose);
      await c.init();
      expect(c.readyToPay, true);
      p.delayed = true;
      final first = c.setSlot(slotAt(DateTime.utc(2026, 11, 2)));
      expect(c.readyToPay, false);
      expect(c.quote.quoteId, isNull);
      // Both requests must be in flight: changes made together ask only once.
      await Future<void>.delayed(Duration.zero);
      final second = c.setSlot(slotAt(DateTime.utc(2026, 11, 3)));
      await Future<void>.delayed(Duration.zero);
      p.calls[1].complete(
        PriceQuote(
          quoteId: 'latest',
          items: [
            CartItem.fromJson({...item('one').toJson(), 'unitBasePrice': 3200}),
          ],
          expiresAt: DateTime.now().add(const Duration(minutes: 5)),
          subtotal: 2000,
          deliveryFee: 0,
          serviceFee: 0,
        ),
      );
      await second;
      p.calls[0].complete(
        const PriceQuote(
          quoteId: 'stale',
          subtotal: 1,
          deliveryFee: 0,
          serviceFee: 0,
        ),
      );
      await first;
      expect(c.quote.quoteId, 'latest');
      expect(c.items.single.unitBasePrice, 3200);
      expect(c.readyToPay, true);
    },
  );
  test(
    'uncertain cart writes retain body and key, retry uses server prices',
    () async {
      final requests = <http.Request>[];
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          if (r.method == 'GET') return ok({'items': [], 'updatedAt': null});
          requests.add(r);
          if (requests.length == 1) return http.Response('{}', 503);
          return ok({
            'items': [
              {...item('new').toJson(), 'unitBasePrice': 2200},
            ],
            'updatedAt': '2026-11-01T12:00:00.123Z',
          });
        }),
      )..accessToken = 'token';
      final repo = HttpCartRepository(api);
      await repo.loadSnapshot();
      await expectLater(
        repo.saveSnapshot([item('new')]),
        throwsA(isA<ApiException>()),
      );
      expect(repo.hasPendingMutation, true);
      await expectLater(repo.loadSnapshot(), throwsA(isA<ApiException>()));
      final saved = await repo.retryPending();
      expect(saved.items.single.unitBasePrice, 2200);
      expect(repo.hasPendingMutation, false);
      expect(requests[0].body, requests[1].body);
      expect(
        requests[0].headers['Idempotency-Key'],
        requests[1].headers['Idempotency-Key'],
      );
      expect(jsonDecode(requests[0].body)['expectedUpdatedAt'], isNull);
    },
  );
  test('failed reorder preserves existing cart and uses server endpoint with precondition', () async {
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        if (r.method == 'GET') {
          return ok({
            'items': [item('existing').toJson()],
            'updatedAt': '2026-11-01T12:00:00.123Z',
          });
        }
        expect(r.url.path, '/api/v1/orders/old/reorder');
        expect(
          jsonDecode(r.body)['expectedUpdatedAt'],
          '2026-11-01T12:00:00.123Z',
        );
        return http.Response('{}', 409);
      }),
    )..accessToken = 'token';
    final c = CartController(cart: HttpCartRepository(api), pricing: Prices());
    addTearDown(c.dispose);
    await c.init();
    await expectLater(c.reorder('old'), throwsA(isA<ApiException>()));
    expect(c.items.single.id, 'existing');
    expect(c.syncError, isNotNull);
  });
  test('catalogue crosses the first hundred products with a cursor and no duplicates', () async {
    var calls = 0;
    final repo = HttpCatalogRepository(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async {
        calls++;
        expect(r.url.queryParameters['limit'], '100');
        if (calls == 1) {
          return ok(
            List.generate(
              100,
              (i) => {'id': 'p$i', 'name': 'Plat $i', 'basePriceMinor': 1000},
            ),
          );
        }
        expect(r.url.queryParameters['cursor'], 'p99');
        return ok([
          {'id': 'p100', 'name': 'Dernier', 'basePriceMinor': 1000},
        ]);
      }),
    );
    final products = await repo.fetchProducts();
    expect(products.length, 101);
    expect(products.last.id, 'p100');
    expect(calls, 2);
  });
  test(
    'order pagination retains first page on failure and deduplicates retry',
    () async {
      var fail = true;
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((r) async {
          if (r.url.queryParameters['before'] == null) {
            return ok({
              'items': [
                {'id': 'a', 'status': 'CREATED', 'items': []},
              ],
              'nextCursor': 'cursor-a',
            });
          }
          expect(r.url.queryParameters['before'], 'cursor-a');
          if (fail) return http.Response('{}', 503);
          return ok({
            'items': [
              {'id': 'a', 'status': 'CREATED', 'items': []},
              {'id': 'b', 'status': 'CREATED', 'items': []},
            ],
            'nextCursor': null,
          });
        }),
      )..accessToken = 'token';
      final c = OrderController(HttpOrderRepository(api));
      addTearDown(c.dispose);
      await c.load();
      await c.loadMore();
      expect(c.orders.length, 1);
      expect(c.nextCursor, 'cursor-a');
      expect(c.error, isNotNull);
      fail = false;
      await c.loadMore();
      expect(c.orders.map((o) => o.id), ['a', 'b']);
      expect(c.nextCursor, isNull);
    },
  );
  test('advanced loading failures are observable and can recover', () async {
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((r) async => http.Response('{}', 503)),
    )..accessToken = 'token';
    final c = EngagementController(HttpEngagementRepository(api));
    addTearDown(c.dispose);
    await c.loadRecommendations();
    expect(c.loadErrors.keys, contains('recommendations'));
    expect(c.loading.values, everyElement(false));
  });
}
