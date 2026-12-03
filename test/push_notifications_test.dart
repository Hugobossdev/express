import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miadounou/core/notifications/notification_parser.dart';
import 'package:miadounou/core/notifications/notification_token_service.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/session_controller.dart';

import 'fixtures/mock_repositories.dart';

class FakeMessaging extends PushMessagingClient {
  AuthorizationStatus permission = AuthorizationStatus.authorized;
  final controller = StreamController<String>.broadcast();
  int tokenCalls = 0, deletions = 0;
  @override
  Future<AuthorizationStatus> status() async => permission;
  @override
  Future<String?> token() async {
    tokenCalls++;
    return 'synthetic-fcm-token';
  }

  @override
  Stream<String> get refreshes => controller.stream;
  @override
  Future<void> deleteToken() async {
    deletions++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final requests = <http.Request>[];
  late FakeMessaging messaging;
  NotificationTokenService service({int status = 200}) {
    messaging = FakeMessaging();
    addTearDown(messaging.controller.close);
    requests.clear();
    return NotificationTokenService(
      HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'data': {}}),
            status,
            headers: {'content-type': 'application/json'},
          );
        }),
      )..accessToken = 'synthetic-session',
      messaging: messaging,
    );
  }

  test('registration success requires backend acknowledgement', () async {
    final tokens = service(status: 503);
    expect(await tokens.register(), isFalse);
  });
  test('undetermined permission never requests a token', () async {
    final tokens = service();
    messaging.permission = AuthorizationStatus.notDetermined;
    expect(await tokens.register(), isFalse);
    expect(messaging.tokenCalls, 0);
    expect(requests, isEmpty);
  });
  test(
    'rotation uses PUT; disable survives login and explicit enable restores it',
    () async {
      final tokens = service();
      expect(await tokens.register(), isTrue);
      messaging.controller.add('rotated-token');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(requests.last.method, 'PUT');
      expect(requests.last.url.path, '/api/v1/devices/token');
      await tokens.unregister(disable: true);
      expect(requests.last.method, 'DELETE');
      expect(jsonDecode(requests.last.body)['appType'], 'CLIENT_APP');
      expect(messaging.deletions, 1);
      expect(await tokens.register(), isFalse);
      expect(await tokens.register(explicitlyEnabled: true), isTrue);
      await tokens.unregister();
    },
  );
  test('sign-out deletes the device while still authenticated', () async {
    final calls = <http.Request>[];
    messaging = FakeMessaging();
    addTearDown(messaging.controller.close);
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        calls.add(request);
        return http.Response(
          jsonEncode({'data': {}}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    )..setTokens({'accessToken': 'synthetic-session', 'refreshToken': 'r'});
    final tokens = NotificationTokenService(api, messaging: messaging);
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
      notificationTokens: tokens,
    )..isAuthenticated = true;
    await session.signOut();
    final deletion = calls.singleWhere((r) => r.method == 'DELETE');
    expect(deletion.url.path, '/api/v1/devices/current');
    expect(deletion.headers['Authorization'], 'Bearer synthetic-session');
    expect(calls.last.url.path, '/api/v1/auth/logout');
    expect(api.accessToken, isNull);
    expect(session.isAuthenticated, isFalse);
    session.dispose();
  });
  test('logout revokes FCM even when API deletion fails', () async {
    final tokens = service(status: 503);
    await expectLater(tokens.unregister(), throwsA(isA<ApiException>()));
    expect(messaging.deletions, 1);
  });
  test(
    'logout prevents a delayed token acquisition from registering',
    () async {
      final tokens = service();
      final registration = tokens.register();
      await tokens.unregister();
      expect(await registration, isFalse);
      expect(requests.where((r) => r.method == 'POST'), isEmpty);
    },
  );
  test(
    'parser maps backend delivery events and rejects external entity IDs',
    () {
      const parser = NotificationParser();
      expect(
        parser
            .parse(const RemoteMessage(data: {'event': 'DELIVERY_DELIVERED'}))!
            .action,
        'RATE_ORDER',
      );
      final message = parser.parse(
        const RemoteMessage(
          data: {
            'event': 'DELIVERY_ASSIGNED',
            'orderId': 'https://evil.test',
            'route': 'https://evil.test',
          },
        ),
      )!;
      expect(message.action, 'TRACK_ORDER');
      expect(message.orderId, isNull);
    },
  );
}
