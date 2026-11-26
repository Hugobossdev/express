import 'fixtures/api_fixtures.dart';

import 'package:go_router/go_router.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';

Map<String, dynamic> quoteFixture() => {
  'id': 'cake-fixture',
  'status': 'OFFERED',
  'version': 2,
  'unitPriceMinor': 4200,
  'requestedAt': DateTime.now()
      .add(const Duration(days: 5))
      .toUtc()
      .toIso8601String(),
  'expiresAt': DateTime.now()
      .add(const Duration(hours: 24))
      .toUtc()
      .toIso8601String(),
  'description': 'Vanille, fleurs en sucre',
  'request': {
    'summary': {'productName': 'Gâteau sur mesure'},
  },
  'quote': {
    'totals': {'deliveryFee': 500, 'total': 4700},
  },
};
http.Response ok(dynamic value) => http.Response(
  encodeApiFixture({'data': value}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
HttpApiClient api(Future<http.Response> Function(http.Request) handler) =>
    HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(handler),
    )..setTokens({
      'accessToken': 'synthetic',
      'refreshToken': 'synthetic-refresh',
    });
void main() {
  testWidgets('quote price and explicit acceptance precede any order request', (
    tester,
  ) async {
    var posts = 0;
    final client = api((r) async {
      if (r.method == 'POST') posts++;
      return ok(quoteFixture());
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFF45D3B),
            ),
          ),
        ),
        home: CakeQuotePage(id: 'cake-fixture', api: client),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total : 4 700 FCFA'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Accepter et payer'),
          )
          .onPressed,
      isNull,
    );
    expect(posts, 0);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Accepter et payer'),
          )
          .onPressed,
      isNotNull,
    );
    expect(posts, 0);
    final semantics = tester.ensureSemantics();
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
  testWidgets('expired quote cannot be accepted', (tester) async {
    final client = api(
      (_) async => ok({...quoteFixture(), 'expiresAt': '2020-01-01T00:00:00Z'}),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CakeQuotePage(id: 'cake-fixture', api: client),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Accepter et payer'), findsNothing);
    expect(find.textContaining('proposition a expiré'), findsOneWidget);
  });
  testWidgets('refreshing a revised quote requires renewed acceptance', (
    tester,
  ) async {
    var reads = 0, posts = 0;
    final client = api((r) async {
      if (r.method == 'POST') posts++;
      reads++;
      return ok(
        reads == 1
            ? quoteFixture()
            : {
                ...quoteFixture(),
                'version': 3,
                'unitPriceMinor': 9200,
                'description': 'Nouvelle réalisation proposée',
                'quote': {
                  'totals': {'deliveryFee': 500, 'total': 9700},
                },
              },
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: CakeQuotePage(id: 'cake-fixture', api: client),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Actualiser'));
    await tester.tap(find.text('Actualiser'));
    await tester.pumpAndSettle();
    expect(find.text('Total : 9 700 FCFA'), findsOneWidget);
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      false,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Accepter et payer'),
          )
          .onPressed,
      isNull,
    );
    expect(posts, 0);
  });
  testWidgets('uncertain cancellation retries the identical action and key', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = api((r) async {
      if (r.method == 'GET') return ok(quoteFixture());
      requests.add(r);
      throw TimeoutException('synthetic response loss');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: CakeQuotePage(id: 'cake-fixture', api: client),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Annuler ma demande'));
    await tester.tap(find.text('Annuler ma demande'));
    await tester.pumpAndSettle();
    expect(find.text('Accepter et payer'), findsNothing);
    await tester.ensureVisible(find.text('Reprendre la même annulation'));
    await tester.tap(find.text('Reprendre la même annulation'));
    await tester.pumpAndSettle();
    expect(requests.length, 2);
    expect(requests[0].body, requests[1].body);
    expect(
      requests[0].headers['idempotency-key'],
      requests[1].headers['idempotency-key'],
    );
  });
  testWidgets(
    'changing session clears the displayed quote and pending actions',
    (tester) async {
      final client = api((_) async => ok(quoteFixture()));
      await tester.pumpWidget(
        MaterialApp(
          home: CakeQuotePage(id: 'cake-fixture', api: client),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Total : 4 700 FCFA'), findsOneWidget);
      client.clearTokens();
      await tester.pumpAndSettle();
      expect(find.text('Total : 4 700 FCFA'), findsNothing);
      expect(find.text('Accepter et payer'), findsNothing);
      expect(find.text('Session modifiée. Ferme ce devis.'), findsOneWidget);
    },
  );
  testWidgets('Cake list empty state is truthful and offers a request', (
    tester,
  ) async {
    final client = api((_) async => ok({'items': [], 'total': 0}));
    await tester.pumpWidget(
      Provider<HttpApiClient>.value(
        value: client,
        child: const MaterialApp(home: CakeQuotesPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Tu n’as pas encore de demande de devis.'),
      findsOneWidget,
    );
    expect(find.text('Demander un devis'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Cake acceptance uses advertised mock provider and routes its order to the shared payment page',
    (tester) async {
      final accepted = <http.Request>[];
      var capabilitiesFail = true;
      final client = api((r) async {
        if (r.url.path.endsWith('/payment-options')) {
          return capabilitiesFail
              ? http.Response('{}', 503)
              : ok({'provider': 'mock', 'mode': 'simulation'});
        }
        if (r.url.path.endsWith('/accept')) {
          accepted.add(r);
          return ok({'id': 'cake-order'});
        }
        return ok(quoteFixture());
      });
      final router = GoRouter(
        initialLocation: '/cake',
        routes: [
          GoRoute(
            path: '/cake',
            builder: (_, s) => CakeQuotePage(id: 'cake-fixture', api: client),
          ),
          GoRoute(
            path: '/paiement',
            builder: (_, s) => Scaffold(
              body: Text(
                'Paiement commun : ${s.uri.queryParameters['commande']}',
              ),
            ),
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Accepter et payer'));
      await tester.pumpAndSettle();
      expect(accepted, isEmpty);
      capabilitiesFail = false;
      await tester.tap(find.text('Accepter et payer'));
      await tester.pumpAndSettle();
      expect(accepted.length, 1);
      expect(jsonDecode(accepted.single.body), {
        'version': 2,
        'paymentMethod': 'mock',
      });
      expect(find.text('Paiement commun : cake-order'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
    },
  );
}
