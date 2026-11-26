import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/features/orders/delivery_proof_card.dart';

/// Lot 3 — le client affiche son code de remise à la demande (jamais automatiquement).
/// Données synthétiques : aucun appel réseau réel.
void main() {
  const orderId = '0b6f4e7a-1111-4111-8111-111111111111';

  HttpApiClient api(Future<http.Response> Function(http.Request) handler) =>
      HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(handler),
      )..accessToken = 'access';

  Future<void> pump(WidgetTester tester, HttpApiClient client) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeliveryProofCard(orderId: orderId, api: client),
          ),
        ),
      );

  testWidgets(
    'the code is requested only on tap, then shown with its validity',
    (tester) async {
      var calls = 0;
      final client = api((request) async {
        calls++;
        expect(request.method, 'POST');
        expect(request.url.path, '/api/v1/orders/$orderId/delivery-proof-code');
        expect(request.headers['authorization'], 'Bearer access');
        return http.Response(
          jsonEncode({
            'data': {
              'code': '042917',
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 10))
                  .toUtc()
                  .toIso8601String(),
            },
          }),
          201,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      await pump(tester, client);
      expect(calls, 0);
      expect(find.byKey(const Key('delivery-proof-code')), findsNothing);
      await tester.tap(find.byKey(const Key('delivery-proof-request')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('042 917'), findsOneWidget);
      expect(find.textContaining('Valable jusqu’à'), findsOneWidget);
      expect(find.text('Nouveau code'), findsOneWidget);
    },
  );

  testWidgets('a refused request explains why without showing a code', (
    tester,
  ) async {
    final client = api(
      (request) async => http.Response(
        jsonEncode({
          'error': {
            'code': 'CONFLICT',
            'message': 'Proof is unavailable at this stage.',
          },
        }),
        409,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await pump(tester, client);
    await tester.tap(find.byKey(const Key('delivery-proof-request')));
    await tester.pumpAndSettle();
    expect(
      find.text('Le code n’est disponible que pendant la livraison.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('delivery-proof-code')), findsNothing);
  });

  testWidgets('a malformed server answer is rejected', (tester) async {
    final client = api(
      (request) async => http.Response(
        jsonEncode({
          'data': {'code': '12', 'expiresAt': 'x'},
        }),
        201,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await pump(tester, client);
    await tester.tap(find.byKey(const Key('delivery-proof-request')));
    await tester.pumpAndSettle();
    expect(find.text('Code de remise indisponible. Réessaie.'), findsOneWidget);
  });
}
