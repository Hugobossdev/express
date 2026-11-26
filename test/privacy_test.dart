import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/privacy_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/account/privacy_tools.dart';

http.Response ok(dynamic data) => http.Response(
  jsonEncode({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test('export follows pages, excludes profile credentials and never publishes a partial export', () async {
    var fail = false;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token');
        if (request.url.path.endsWith('/me')) {
          return ok({
            'id': 'customer',
            'email': 'demo@example.test',
            'passwordHash': 'must-not-export',
          });
        }
        if (request.url.path.endsWith('/addresses')) {
          if (fail) return http.Response('{}', 503);
          if (request.url.queryParameters['cursor'] == null) {
            return ok({
              'items': [
                {'id': 'address-1'},
              ],
              'nextCursor': 'next',
            });
          }
          expect(request.url.queryParameters['cursor'], 'next');
          return ok({
            'items': [
              {'id': 'address-2'},
            ],
            'nextCursor': null,
          });
        }
        return ok({'items': [], 'nextCursor': null});
      }),
    );
    api.accessToken = 'token';
    final controller = PrivacyController(HttpAuthRepository(api));
    await controller.export();
    final data = jsonDecode(controller.exportJson!);
    expect(data['addresses'], hasLength(2));
    expect(controller.exportJson, isNot(contains('must-not-export')));
    expect(data['subscriptions'], isEmpty);
    expect(data['reviews'], isEmpty);
    fail = true;
    await controller.export();
    expect(controller.exportJson, isNull);
    expect(controller.error, isNotNull);
    expect(controller.busy, isFalse);
    controller.dispose();
  });

  test(
    'deletion request keeps its idempotency key after network failure',
    () async {
      final keys = <String?>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/me/deletion-requests');
          expect(jsonDecode(request.body), {'confirm': true});
          keys.add(request.headers['Idempotency-Key']);
          if (keys.length == 1) return http.Response('{}', 503);
          return ok({'ticketId': 'ticket-1', 'status': 'REQUESTED'});
        }),
      );
      api.accessToken = 'token';
      final controller = PrivacyController(HttpAuthRepository(api));
      await controller.requestDeletion();
      expect(controller.deletionTicketId, isNull);
      await controller.requestDeletion();
      expect(controller.deletionTicketId, 'ticket-1');
      expect(keys.toSet(), hasLength(1));
      expect(keys.first, isNotEmpty);
      controller.dispose();
    },
  );

  testWidgets(
    'privacy sends a deletion request only after explicit confirmation',
    (tester) async {
      var calls = 0;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          calls++;
          return ok({'ticketId': 'ticket-1', 'status': 'REQUESTED'});
        }),
      );
      api.accessToken = 'token';
      final auth = HttpAuthRepository(api);
      final session = SessionController(
        auth: auth,
        delivery: MockDeliveryRepository(),
      )..isAuthenticated = true;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<AuthRepository>.value(value: auth),
            ChangeNotifierProvider.value(value: session),
          ],
          child: const MaterialApp(home: Scaffold(body: PrivacyTools())),
        ),
      );
      await tester.tap(find.text('Demander la suppression de mon compte'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sous 30 jours'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text('Demander la suppression de mon compte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(
        find.text('Demande enregistrée. Le compte n’est pas encore supprimé.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    },
  );
}
