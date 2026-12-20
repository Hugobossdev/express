import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/delivery_messages.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/features/orders/delivery_chat_page.dart';

/// A fake Core API for `/orders/order/messages`, recording what was sent.
class _Server {
  bool open = true;
  final messages = <Map<String, dynamic>>[
    {
      'id': 'm1',
      'fromMe': false,
      'body': 'Je suis devant la pharmacie',
      'createdAt': '2026-12-04T12:00:00.000Z',
    },
  ];
  final posts = <(String body, String? key)>[];

  /// Answers queued for the next POSTs; empty means success.
  final failures = <http.Response>[];

  http.Response _json(Object body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET') {
      return _json({
        'data': {'open': open, 'messages': messages},
      });
    }
    final body = (jsonDecode(request.body) as Map)['body'] as String;
    posts.add((body, request.headers['Idempotency-Key']));
    if (failures.isNotEmpty) return failures.removeAt(0);
    final message = {
      'id': 'm${messages.length + 1}',
      'fromMe': true,
      'body': body,
      'createdAt': '2026-12-04T12:01:00.000Z',
    };
    messages.add(message);
    return _json({'data': message}, 201);
  }
}

Future<_Server> _pump(WidgetTester tester, {bool open = true}) async {
  final server = _Server()..open = open;
  final api = HttpApiClient(
    baseUrl: 'https://fixture.test/api/v1',
    client: MockClient(server.handle),
  )..accessToken = 'synthetic';
  await tester.pumpWidget(
    MaterialApp(
      home: DeliveryChatPage(orderId: 'order', api: DeliveryMessagesApi(api)),
    ),
  );
  await tester.pumpAndSettle();
  return server;
}

Future<void> _close(WidgetTester tester) =>
    tester.pumpWidget(const SizedBox()); // stops the 5 s refresh

_FakeSocket _newSocket(List<_FakeSocket> all) {
  final s = _FakeSocket();
  all.add(s);
  return s;
}

class _FakeSocket implements io.Socket {
  final handlers = <String, Function>{};
  Function? subscribeAck;
  @override
  bool connected = false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Function() on(String event, Function(dynamic) handler) {
    handlers[event] = handler;
    return () => handlers.remove(event);
  }

  @override
  io.Socket connect() {
    connected = true;
    handlers['connect']?.call(null);
    return this;
  }

  @override
  void emitWithAck(
    String event,
    dynamic data, {
    Function? ack,
    bool binary = false,
  }) => subscribeAck = ack;
  @override
  void dispose() => connected = false;
}

void main() {
  testWidgets('opens the realtime channel at once and reads on state.changed', (
    tester,
  ) async {
    final sockets = <_FakeSocket>[];
    var gets = 0;
    final api = HttpApiClient(
      baseUrl: 'https://fixture.test/api/v1',
      client: MockClient((request) async {
        gets++;
        return http.Response(
          jsonEncode({
            'data': {'open': true, 'messages': []},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    )..accessToken = 'synthetic';
    await tester.pumpWidget(
      MaterialApp(
        home: DeliveryChatPage(
          orderId: 'order',
          api: DeliveryMessagesApi(api),
          socketFactory: (_, _) => _newSocket(sockets),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(sockets, hasLength(1));
    expect(sockets.single.connected, isTrue);
    sockets.single.subscribeAck!({'ok': true}); // authorized: refresh once
    await tester.pumpAndSettle();
    final afterAck = gets;
    // Live: the 5 s poll only fires every 15 s.
    await tester.pump(const Duration(seconds: 10));
    expect(gets, afterAck);
    await tester.pump(const Duration(seconds: 5));
    expect(gets, afterAck + 1);
    sockets.single.handlers['state.changed']!({'orderId': 'order'});
    await tester.pumpAndSettle();
    expect(gets, afterAck + 2);
    // Socket lost: back to every 5 s.
    sockets.single.handlers['disconnect']!(null);
    await tester.pump(const Duration(seconds: 5));
    expect(gets, afterAck + 3);
    await _close(tester);
  });

  testWidgets('a slow API never has more than one read in flight', (
    tester,
  ) async {
    var inFlight = 0, maxInFlight = 0;
    final api = HttpApiClient(
      baseUrl: 'https://fixture.test/api/v1',
      client: MockClient((request) async {
        maxInFlight = ++inFlight > maxInFlight ? inFlight : maxInFlight;
        await Future<void>.delayed(const Duration(seconds: 12));
        inFlight--;
        return http.Response(
          jsonEncode({
            'data': {'open': true, 'messages': []},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    )..accessToken = 'synthetic';
    await tester.pumpWidget(
      MaterialApp(
        home: DeliveryChatPage(orderId: 'order', api: DeliveryMessagesApi(api)),
      ),
    );
    await tester.pump(const Duration(seconds: 40));
    expect(maxInFlight, 1);
    await _close(tester);
    await tester.pump(const Duration(seconds: 13)); // drains the slow answer
  });

  testWidgets('reads the thread and sends a quick reply once', (tester) async {
    final server = await _pump(tester);
    expect(find.text('Je suis devant la pharmacie'), findsOneWidget);
    expect(find.textContaining('aucun numéro de téléphone'), findsOneWidget);
    await tester.tap(find.text('Je descends'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Envoyer le message'));
    await tester.pumpAndSettle();
    expect(server.posts.single.$1, 'Je descends');
    expect(server.posts.single.$2, isNotNull);
    expect(find.text('Je descends'), findsNWidgets(2)); // chip + bubble
    await _close(tester);
  });

  testWidgets('a lost answer is retried with the same key', (tester) async {
    final server = await _pump(tester);
    server.failures.add(
      http.Response(
        jsonEncode({
          'error': {'code': 'PROVIDER_UNAVAILABLE', 'message': 'down'},
        }),
        503,
      ),
    );
    await tester.enterText(find.byType(TextField), 'Code portail 4521');
    await tester.tap(find.bySemanticsLabel('Envoyer le message'));
    await tester.pumpAndSettle();
    expect(find.textContaining('indisponible'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Envoyer le message'));
    await tester.pumpAndSettle();
    expect(server.posts, hasLength(2));
    expect(server.posts[0].$2, server.posts[1].$2);
    expect(find.text('Code portail 4521'), findsOneWidget); // bubble only
    await _close(tester);
  });

  testWidgets('a phone number refusal shows the server reason', (tester) async {
    final server = await _pump(tester);
    const reason =
        'Les numéros de téléphone ne peuvent pas être partagés dans la messagerie.';
    server.failures.add(
      http.Response(
        jsonEncode({
          'error': {'code': 'PHONE_NUMBER_BLOCKED', 'message': reason},
        }),
        400,
      ),
    );
    await tester.enterText(find.byType(TextField), 'Appelle le 0712345678');
    await tester.tap(find.bySemanticsLabel('Envoyer le message'));
    await tester.pumpAndSettle();
    expect(find.text(reason), findsOneWidget);
    expect(server.messages, hasLength(1));
    await _close(tester);
  });

  testWidgets('a closed thread stays readable without a composer', (
    tester,
  ) async {
    await _pump(tester, open: false);
    expect(find.text('Je suis devant la pharmacie'), findsOneWidget);
    expect(find.textContaining('messagerie est fermée'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await _close(tester);
  });

  test('messaging is offered only from assignment to the doorstep', () {
    for (final s in ['ASSIGNED', 'PICKED_UP', 'ARRIVED']) {
      expect(deliveryMessagingStatuses, contains(s));
    }
    for (final s in ['UNASSIGNED', 'OFFERED', 'DELIVERED', 'FAILED']) {
      expect(deliveryMessagingStatuses, isNot(contains(s)));
    }
  });
}
