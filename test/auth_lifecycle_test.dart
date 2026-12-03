import 'fixtures/api_fixtures.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/session_controller.dart';

http.Response response(Object data, [int status = 200]) => http.Response(
  encodeApiFixture({'data': data}),
  status,
  headers: {'content-type': 'application/json'},
);
const credentials = {
  'accessToken': 'access-old',
  'refreshToken': 'refresh-old',
};
void main() {
  for (final existing in [false, true]) {
    test(
      'OTP ${existing ? 'login' : 'signup'} loads the server identity and saves only the name',
      () async {
        var name = existing ? 'Awa' : '';
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient((req) async {
            if (req.url.path.endsWith('/request')) {
              return response({'challengeId': 'challenge'});
            }
            if (req.url.path.endsWith('/verify')) return response(credentials);
            if (req.url.path.endsWith('/logout')) return response({});
            expect(req.headers['Authorization'], 'Bearer access-old');
            if (req.method == 'PATCH') {
              final body = jsonDecode(req.body);
              expect(body, {'displayName': 'Awa Koné'});
              name = body['displayName'];
            }
            return response({
              'id': 'customer',
              'role': 'CUSTOMER',
              'displayName': name,
              'email': 'awa@example.test',
            });
          }),
        );
        final session = SessionController(
          auth: HttpAuthRepository(api),
          delivery: MockDeliveryRepository(),
        );
        await session.requestOtp('awa@example.test', channel: 'email');
        expect(await session.verifyOtp('123456'), isTrue);
        expect(session.needsProfile, !existing);
        await session.updateProfile(fullName: 'Awa Koné');
        expect(session.needsProfile, isFalse);
        expect(session.user!.fullName, 'Awa Koné');
        await session.signOut();
        expect(api.accessToken, isNull);
        expect(session.user, isNull);
        session.dispose();
      },
    );
  }
  test('a sign-up left before the name resumes on the profile step', () {
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    expect(session.launchLocation, '/onboarding');
    session.onboardingDone = true;
    expect(session.launchLocation, '/accueil');
    session
      ..isAuthenticated = true
      ..user = AppUser(
        id: 'customer',
        fullName: ' ',
        phone: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
    expect(session.launchLocation, '/inscription');
    session.user = session.user!.copyWith(fullName: 'Awa');
    expect(session.launchLocation, '/accueil');
    session.dispose();
  });
  test('failed profile fetch after OTP revokes incomplete login and clears credentials', () async {
    var revoked = false;
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/request')) {
          return response({'challengeId': 'challenge'});
        }
        if (req.url.path.endsWith('/verify')) return response(credentials);
        if (req.url.path.endsWith('/logout')) {
          revoked = true;
          return response({});
        }
        return response({}, 503);
      }),
    );
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
    );
    await session.requestOtp('awa@example.test', channel: 'email');
    expect(await session.verifyOtp('123456'), isFalse);
    expect(revoked, isTrue);
    expect(api.accessToken, isNull);
    expect(session.isAuthenticated, isFalse);
    expect(session.pendingPhone, isNull);
    session.dispose();
  });
  test('concurrent expired requests share one refresh', () async {
    var rotations = 0;
    final gate = Completer<void>();
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/refresh')) {
          rotations++;
          await gate.future;
          return response({
            'accessToken': 'access-new',
            'refreshToken': 'refresh-new',
          });
        }
        return response(
          {},
          req.headers['Authorization'] == 'Bearer access-old' ? 401 : 200,
        );
      }),
    )..setTokens(credentials);
    final requests = [
      api.get('/me', authenticated: true),
      api.get('/me', authenticated: true),
    ];
    await Future<void>.delayed(const Duration(milliseconds: 10));
    gate.complete();
    await Future.wait(requests);
    expect(rotations, 1);
  });
  test('late refresh cannot restore a logged-out session', () async {
    final gate = Completer<void>(), started = Completer<void>();
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/refresh')) {
          started.complete();
          await gate.future;
          return response({
            'accessToken': 'access-new',
            'refreshToken': 'refresh-new',
          });
        }
        return response({}, 401);
      }),
    )..setTokens(credentials);
    final request = api.get('/me', authenticated: true);
    final assertion = expectLater(request, throwsA(isA<ApiException>()));
    await started.future;
    api.clearTokens();
    gate.complete();
    await assertion;
    expect(api.accessToken, isNull);
  });
  test(
    'temporary refresh outage preserves session; rejected refresh expires it',
    () async {
      for (final status in [503, 401]) {
        var expired = 0;
        final api = HttpApiClient(
          baseUrl: 'https://example.test/api/v1',
          client: MockClient(
            (req) async =>
                response({}, req.url.path.endsWith('/refresh') ? status : 401),
          ),
        )..setTokens(credentials);
        api.onSessionExpired = () => expired++;
        await expectLater(
          api.get('/me', authenticated: true),
          throwsA(isA<ApiException>()),
        );
        expect(expired, status == 401 ? 1 : 0);
        expect(api.accessToken, status == 401 ? null : 'access-old');
      }
    },
  );
  test(
    'development OTP is never advertised as a delivered real code',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient(
          (_) async =>
              response({'challengeId': 'challenge', 'devOtp': '123456'}),
        ),
      );
      await expectLater(
        HttpAuthRepository(api)
            .requestOtp('awa@example.test', channel: 'email'),
        throwsA(isA<ApiException>()),
      );
    },
  );
  test('logout cancels a delayed OTP verification before credentials are installed', () async {
    final gate = Completer<void>(), started = Completer<void>();
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((req) async {
        if (req.url.path.endsWith('/request')) {
          return response({'challengeId': 'challenge'});
        }
        if (req.url.path.endsWith('/verify')) {
          started.complete();
          await gate.future;
          return response(credentials);
        }
        return response({});
      }),
    );
    final auth = HttpAuthRepository(api);
    await auth.requestOtp('awa@example.test', channel: 'email');
    final verification = auth.verifyOtp('awa@example.test', '123456');
    final assertion = expectLater(verification, throwsA(isA<ApiException>()));
    await started.future;
    await auth.logout();
    gate.complete();
    await assertion;
    expect(api.accessToken, isNull);
  });
}
