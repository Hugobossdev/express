import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/session/session_persistence.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'miadounou.express.refreshToken';

HttpApiClient _client(Future<http.Response> Function(http.Request) handler) =>
    HttpApiClient(baseUrl: 'https://api.test', client: MockClient(handler));

http.Response _tokens(String access, String refresh) => http.Response(
  jsonEncode({'accessToken': access, 'refreshToken': refresh}),
  200,
  headers: {'content-type': 'application/json'},
);

Future<String?> _stored() => const FlutterSecureStorage().read(key: _key);

/// Lets the chained secure-storage writes settle.
Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'a signed-in session survives a restart and rotates the token',
    () async {
      final first = _client((_) async => http.Response('{}', 200));
      StoredSession(first);
      first.setTokens({'accessToken': 'a1', 'refreshToken': 'r1'});
      await _flush();
      expect(await _stored(), 'r1');

      String? sent;
      final relaunched = _client((request) async {
        expect(request.url.path, '/auth/refresh');
        sent = (jsonDecode(request.body) as Map)['refreshToken'] as String?;
        return _tokens('a2', 'r2');
      });
      final restored = await StoredSession(relaunched).restoreTokens();
      await _flush();

      expect(restored, isTrue);
      expect(sent, 'r1');
      expect(relaunched.accessToken, 'a2');
      expect(await _stored(), 'r2');
    },
  );

  test('a token the server rejects is forgotten', () async {
    FlutterSecureStorage.setMockInitialValues({_key: 'revoked'});
    final api = _client((_) async => http.Response('{"message":"x"}', 401));

    expect(await StoredSession(api).restoreTokens(), isFalse);
    await _flush();
    expect(api.refreshToken, isNull);
    expect(await _stored(), isNull);
  });

  test('being offline at startup keeps the stored session for later', () async {
    FlutterSecureStorage.setMockInitialValues({_key: 'r1'});
    var calls = 0;
    final api = _client((_) async {
      calls++;
      throw http.ClientException('offline');
    });

    expect(await StoredSession(api).restoreTokens(), isFalse);
    await _flush();
    expect(api.refreshToken, isNull);
    expect(await _stored(), 'r1');
    expect(calls, 1); // resending a maybe-rotated token is a replay
  });

  test('signing out erases the stored session', () async {
    FlutterSecureStorage.setMockInitialValues({_key: 'r1'});
    final api = _client((_) async => http.Response('{}', 200));
    StoredSession(api);

    api.clearTokens();
    await _flush();
    expect(await _stored(), isNull);
  });

  test('onboarding is remembered across restarts', () async {
    final api = _client((_) async => http.Response('{}', 200));
    expect(await StoredSession(api).readOnboardingDone(), isFalse);
    await StoredSession(api).saveOnboardingDone();
    expect(await StoredSession(api).readOnboardingDone(), isTrue);
  });
}
