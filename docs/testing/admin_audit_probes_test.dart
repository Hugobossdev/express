import '../../admin/test/support/mutation_backend.dart';
import '../../admin/test/support/report_fixture.dart';

// Historical audit probes now assert corrected L01/L04/L05 behavior.
// Run from admin: flutter test --no-pub ../docs/testing/admin_audit_probes_test.dart
// Remove/update these probes when correcting the corresponding audit findings.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou_admin/core/admin_api.dart';

http.Response ok(dynamic data) => http.Response(
  jsonEncode({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  test(
    'AUD-01 corrected: KDS preserves item customizations, notes and allergens',
    () {
      final ticket = AdminKdsTicket.fromJson({
        'id': 'ticket-1',
        'orderId': 'order-1',
        'status': 'QUEUED',
        'order': {
          'items': [
            {
              'name': 'Bowl',
              'quantity': 1,
              'note': 'Sans oignon',
              'modifiers': [
                {'optionLabel': 'Sauce à part'},
              ],
              'allergens': ['Arachides'],
            },
          ],
          'instructions': '',
        },
      });
      expect(ticket.items, 'Bowl × 1');
      expect(ticket.instructions, isEmpty);
      final item = ticket.orderedItems.single;
      expect(item.note, 'Sans oignon');
      expect(item.options.single.label, 'Sauce à part');
      expect(item.allergens, ['Arachides']);
    },
  );
  test('AUD-05 corrected: uncertain refund keeps its original UUID', () async {
    final backend = MutationBackend((request) async => ok({}))
      ..unavailable = true;
    final api =
        AdminApiClient(
            baseUrl: 'https://api.example.test/api/v1',
            client: MockClient(backend.call),
          )
          ..accessToken = 'test'
          ..kitchenScope.configure(const [
            AdminDashboardKitchen(id: 'kitchen-test', name: 'Test'),
          ], role: 'ADMIN');
    for (var attempt = 0; attempt < 2; attempt++) {
      await expectLater(
        api.refundOrder('order-1', amount: 1000, reason: 'audit'),
        throwsA(isA<AdminApiException>()),
      );
    }
    expect(backend.rows, hasLength(1));
    expect(backend.rows.values.single['state'], 'UNKNOWN');
  });

  test(
    'AUD-06 corrected: finance refresh retains selected date range',
    () async {
      final requests = <Uri>[];
      final api = AdminApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          requests.add(request.url);
          if (request.url.path.endsWith('/finance'))
            return ok(reportFixture(request.url));
          return ok({'items': [], 'total': 0});
        }),
      );
      api.accessToken = 'test';
      final controller = AdminFinanceController(api);
      await controller.load(
        from: '2026-10-08T00:00:00Z',
        to: '2026-10-15T00:00:00Z',
      );
      expect(
        requests.every((uri) => uri.queryParameters.containsKey('from')),
        isTrue,
      );
      requests.clear();
      await controller.load();
      expect(
        requests.every(
          (uri) =>
              uri.queryParameters['from'] == '2026-10-08T00:00:00Z' &&
              uri.queryParameters['to'] == '2026-10-15T00:00:00Z',
        ),
        isTrue,
      );
      controller.dispose();
    },
  );

  test(
    'AUD-07 corrected: failed remote logout exits authenticated shell',
    () async {
      final api = AdminApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async => http.Response('{}', 503)),
      );
      api.accessToken = 'test';
      final session = AdminSessionController(api)
        ..state = AdminSessionState.authenticated;
      await session.signOut();
      expect(api.accessToken, isNull);
      expect(session.state, AdminSessionState.signedOut);
      session.dispose();
    },
  );
}
