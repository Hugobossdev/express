import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:go_router/go_router.dart';
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_router.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';
import 'package:provider/provider.dart';

import 'fixtures/mock_repositories.dart';

http.Response _ok(dynamic data) => http.Response(
  jsonEncode({
    'data': data,
    'meta': {'requestId': 'test'},
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

HttpApiClient _api(List<http.Request> seen, [dynamic data = const {}]) =>
    HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((r) async {
        seen.add(r);
        return _ok(data);
      }),
    )..setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});

void main() {
  test(
    'la liste des gâteaux encode kitchenId et curseur dans la requête',
    () async {
      final seen = <http.Request>[];
      final repository = CakeQuotesRepository(
        _api(seen, [
          {'id': 'g1'},
        ]),
      );
      final rows = await repository.products(
        kitchenId: 'k 1',
        cursor: 'a&b+c=',
      );
      expect(rows.single['id'], 'g1');
      final url = seen.single.url;
      expect(url.path, endsWith('/catalog/products'));
      expect(url.queryParameters, {
        'customization': 'cake',
        'limit': '25',
        'kitchenId': 'k 1',
        'cursor': 'a&b+c=',
      });
      expect(url.query, isNot(contains('a&b+c=')));
      expect(seen.single.headers['Authorization'], isNull);
    },
  );

  test(
    'sans cuisine ni curseur, seuls customization et limit sont envoyés',
    () async {
      final seen = <http.Request>[];
      await CakeQuotesRepository(_api(seen, [])).products();
      expect(seen.single.url.queryParameters, {
        'customization': 'cake',
        'limit': '25',
      });
    },
  );

  test('liste, détail et gâteau initial utilisent les bonnes routes', () async {
    final seen = <http.Request>[];
    final repository = CakeQuotesRepository(
      _api(seen, {'id': 'q1', 'items': [], 'total': 0}),
    );
    await repository.list(page: 2);
    await repository.detail('q1');
    await repository.product('g1');
    expect(seen.map((r) => r.url.path.replaceFirst('/api/v1', '')), [
      '/cake-quotes',
      '/cake-quotes/q1',
      '/catalog/products/g1',
    ]);
    expect(seen[0].url.queryParameters, {'page': '2', 'limit': '20'});
    expect(seen[0].headers['Authorization'], 'Bearer access');
    expect(seen[1].headers['Authorization'], 'Bearer access');
    expect(seen[2].headers['Authorization'], isNull);
  });

  test(
    'création, acceptation et annulation envoient clé d’idempotence et corps',
    () async {
      final seen = <http.Request>[];
      final repository = CakeQuotesRepository(_api(seen, {'id': 'q1'}));
      await repository.create({'addressId': 'a'}, idempotencyKey: 'k-create');
      await repository.act('q1', 'accept', {
        'version': 3,
        'paymentMethod': 'saspay',
      }, idempotencyKey: 'k-accept');
      await repository.act('q1', 'cancel', {
        'version': 3,
        'reason': 'raison',
      }, idempotencyKey: 'k-cancel');
      expect(
        seen.map(
          (r) => [
            r.method,
            r.url.path.replaceFirst('/api/v1', ''),
            r.headers['Idempotency-Key'],
          ],
        ),
        [
          ['POST', '/cake-quotes', 'k-create'],
          ['POST', '/cake-quotes/q1/accept', 'k-accept'],
          ['POST', '/cake-quotes/q1/cancel', 'k-cancel'],
        ],
      );
      expect(jsonDecode(seen[1].body), {
        'version': 3,
        'paymentMethod': 'saspay',
      });
      expect(
        seen.every((r) => r.headers['Authorization'] == 'Bearer access'),
        isTrue,
      );
    },
  );

  testWidgets(
    'la demande réutilise les adresses de la session sans relire /me/addresses',
    (tester) async {
      final seen = <http.Request>[];
      final api = _api(seen, []);
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      await tester.runAsync(session.loadAddresses);
      expect(session.addresses, isNotEmpty);
      await tester.pumpWidget(
        ChangeNotifierProvider<SessionController>.value(
          value: session,
          child: MaterialApp(home: CakeRequestPage(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(seen.where((r) => r.url.path.endsWith('/me/addresses')), isEmpty);
      final field = find.text('Adresse de livraison');
      await tester.ensureVisible(field);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(find.textContaining(session.addresses.first.label), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    },
  );

  test(
    'l’action OPEN_CAKE_QUOTE ouvre la liste des devis, pas les notifications',
    () {
      final router = GoRouter(
        routes: [
          for (final path in [
            '/',
            AppRoutes.cakeBuilder,
            AppRoutes.notifications,
          ])
            GoRoute(path: path, builder: (_, _) => const SizedBox()),
        ],
      );
      NotificationRouter(router).open(
        const ParsedNotification(
          title: 'Proposition reçue',
          body: 'b',
          event: 'CAKE_OFFERED',
          action: 'OPEN_CAKE_QUOTE',
          data: {},
          notificationId: 'n',
        ),
      );
      expect(
        router.routeInformationProvider.value.uri.path,
        AppRoutes.cakeBuilder,
      );
    },
  );

  testWidgets(
    'un devis EXPIRED affiche « Expirée » et le message d’expiration',
    (tester) async {
      final api = _api([], {
        'id': 'q1',
        'status': 'EXPIRED',
        'version': 3,
        'unitPriceMinor': 4200,
        'requestedAt': DateTime.now()
            .add(const Duration(days: 5))
            .toUtc()
            .toIso8601String(),
        'expiresAt': DateTime.now()
            .subtract(const Duration(hours: 1))
            .toUtc()
            .toIso8601String(),
        'request': {
          'summary': {'productName': 'Gâteau'},
        },
      });
      await tester.pumpWidget(
        MaterialApp(
          home: CakeQuotePage(id: 'q1', api: api),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Expirée'), findsOneWidget);
      expect(find.textContaining('Cette proposition a expiré'), findsOneWidget);
      expect(find.text('EXPIRED'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
