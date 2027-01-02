import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/validation/auth_error_message.dart';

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
  test('export follows pages over every personal data section and never publishes a partial export', () async {
    var fail = false;
    final sections = <String>[];
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token');
        expect(request.url.path, startsWith('/api/v1/me/data-export/'));
        final section = request.url.pathSegments.last;
        if (request.url.queryParameters['cursor'] == null) sections.add(section);
        if (section == 'profile') {
          return ok({
            'items': [
              {'id': 'customer', 'email': 'demo@example.test'},
            ],
            'nextCursor': null,
          });
        }
        if (section == 'addresses') {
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
    expect(sections, [
      'profile',
      'addresses',
      'orders',
      'payments',
      'favorites',
      'loyalty',
      'tickets',
      'messages',
      'delivery-messages',
      'cake-quotes',
      'files',
      'consents',
      'notifications',
      'devices',
      'sessions',
      'schedules',
      'meal-weeks',
      'subscriptions',
      'subscription-periods',
      'included-meals',
      'reviews',
      'compositions',
      'groups',
      'group-memberships',
      'group-lines',
    ]);
    expect(data['profile'], [
      {'id': 'customer', 'email': 'demo@example.test'},
    ]);
    expect(data['addresses'], hasLength(2));
    expect(data['payments'], isEmpty);
    expect(data['delivery-messages'], isEmpty);
    fail = true;
    await controller.export();
    expect(controller.exportJson, isNull);
    expect(controller.error, isNotNull);
    expect(controller.busy, isFalse);
    controller.dispose();
  });

  test('sign-in refused for an account awaiting deletion says why', () {
    expect(
      authErrorMessage(
        const ApiException('x', statusCode: 403, code: 'ACCOUNT_DELETION_PENDING'),
        fallback: 'Code non vérifié.',
      ),
      'Ce compte est en cours de suppression : tu ne peux plus t’y connecter.',
    );
    expect(
      authErrorMessage(const ApiException('x', statusCode: 403), fallback: 'Code non vérifié.'),
      'Code non vérifié.',
    );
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
    'privacy sends a deletion request only after explicit confirmation, then signs out',
    (tester) async {
      final paths = <String>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/auth/logout')) return ok({'success': true});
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
      expect(find.textContaining('déconnectés immédiatement'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(paths, isEmpty);
      await tester.tap(find.text('Demander la suppression de mon compte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(paths.where((p) => p.endsWith('/me/deletion-requests')), hasLength(1));
      expect(session.isAuthenticated, isFalse);
      expect(api.accessToken, isNull);
      expect(
        find.text(
          'Demande enregistrée : tes appareils sont déconnectés. Tes données personnelles seront anonymisées sous 30 jours.',
        ),
        findsOneWidget,
      );
      expect(find.text('Se connecter pour gérer mes données'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    },
  );

  testWidgets(
    'deletion refused during an order in progress shows the server reason and keeps the session',
    (tester) async {
      const reason =
          'Tu as une commande en cours : attends sa livraison ou annule-la avant de supprimer ton compte.';
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (request) async => http.Response(
            jsonEncode({
              'error': {
                'code': 'ACCOUNT_DELETION_ORDER_IN_PROGRESS',
                'message': reason,
              },
            }),
            409,
            headers: {'content-type': 'application/json'},
          ),
        ),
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
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(find.text(reason), findsOneWidget);
      expect(session.isAuthenticated, isTrue);
      expect(api.accessToken, 'token');
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
    },
  );
}
