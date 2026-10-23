import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/orders/orders_page.dart';

http.Response page(List<String> ids, [String? next]) => http.Response(
  jsonEncode({
    'items': ids
        .map((id) => {'id': id, 'status': 'COMPLETED', 'items': []})
        .toList(),
    'nextCursor': next,
  }),
  200,
);
OrderController controller(
  Future<http.Response> Function(http.Request) handler,
) {
  final api = HttpApiClient(
    baseUrl: 'https://api.test',
    client: MockClient(handler),
  );
  api.accessToken = 'test';
  return OrderController(HttpOrderRepository(api));
}

void main() {
  test(
    'loads beyond 100 with owned before cursor and removes duplicates',
    () async {
      final c = controller((r) async {
        expect(r.url.queryParameters['limit'], '100');
        if (r.url.queryParameters['before'] == null) {
          return page(List.generate(100, (i) => 'order-$i'), 'cursor /+');
        }
        expect(r.url.queryParameters['before'], 'cursor /+');
        return page(['order-99', 'order-100']);
      });
      await c.load();
      expect(c.orders.length, 100);
      await c.loadMore();
      expect(c.orders.length, 101);
      expect(c.hasMore, false);
    },
  );
  test('page failure retains list and cursor then retries; repeated cursor rejected', () async {
    var mode = 0;
    final c = controller((r) async {
      if (r.url.queryParameters['before'] == null) return page(['A'], 'A');
      if (mode == 0) return http.Response('{}', 503);
      return page(['B'], mode == 1 ? 'A' : null);
    });
    await c.load();
    await c.loadMore();
    expect(c.moreError, isNotNull);
    expect(c.orders.single.id, 'A');
    mode = 1;
    await c.loadMore();
    expect(c.moreError, isNotNull);
    expect(c.orders.single.id, 'A');
    mode = 2;
    await c.loadMore();
    expect(c.orders.map((o) => o.id), ['A', 'B']);
    expect(c.moreError, isNull);
  });
  for (final reset in [false, true]) {
    test(
      'late page ignored after ${reset ? 'account reset' : 'refresh'}; duplicate click ignored',
      () async {
        final pending = Completer<http.Response>();
        var calls = 0;
        var initial = true;
        final c = controller((r) async {
          if (r.url.queryParameters['before'] != null) {
            calls++;
            return pending.future;
          }
          return page([initial ? 'A' : 'new'], initial ? 'A' : null);
        });
        await c.load();
        final loading = c.loadMore();
        await Future<void>.delayed(Duration.zero);
        await c.loadMore();
        expect(calls, 1);
        if (reset) {
          c.resetAccount();
        } else {
          initial = false;
          await c.load();
        }
        pending.complete(page(['old']));
        await loading;
        expect(c.orders.map((o) => o.id), reset ? <String>[] : ['new']);
        expect(c.loadingMore, false);
        expect(c.hasMore, false);
      },
    );
  }
  test('older initial load cannot replace refreshed list', () async {
    final pending = Completer<http.Response>();
    var calls = 0;
    final c = controller(
      (_) async => ++calls == 1 ? pending.future : page(['new']),
    );
    final first = c.load();
    await Future<void>.delayed(Duration.zero);
    await c.load();
    pending.complete(page(['old'], 'old'));
    await first;
    expect(c.orders.single.id, 'new');
    expect(c.hasMore, false);
  });
  testWidgets('pagination remains reachable in an empty filtered tab', (
    tester,
  ) async {
    final c = controller(
      (r) async => r.url.queryParameters['before'] == null
          ? page(['A'], 'A')
          : page(['B']),
    );
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: c),
          ChangeNotifierProvider.value(value: session),
        ],
        child: const MaterialApp(home: OrdersPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Aucune commande dans les résultats chargés'),
      findsOneWidget,
    );
    await tester.tap(find.text('Charger la suite'));
    await tester.pumpAndSettle();
    expect(c.orders.length, 2);
    expect(find.text('Charger la suite'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
