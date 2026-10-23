import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/repositories/session_storage.dart';
import 'package:miadounou/core/repositories/secure_session_storage.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/session_bootstrap.dart';

class Store implements RefreshTokenStore {
  Store(this.token);
  String? token;
  bool fail = false;
  final writes = <String?>[];
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String? value) async {
    if (fail) throw StateError('storage');
    writes.add(value);
    token = value;
  }
}

http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
AppUser profile(String id) => AppUser(
  id: id,
  fullName: id,
  phone: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class Auth extends MockAuthRepository implements RestorableAuthRepository {
  Auth(this.id);
  final String id;
  Completer<bool>? restoration;
  @override
  Future<bool> restoreSession() async =>
      restoration == null ? true : restoration!.future;
  @override
  Future<AppUser?> fetchCurrentUser() async => profile(id);
}

class Delivery extends MockDeliveryRepository {
  @override
  Future<List<Address>> fetchAddresses() async => [];
}

void main() {
  test(
    'failed rotation storage invalidates private state even if deletion fails',
    () async {
      final store = Store('refresh');
      var expired = 0;
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        sessionStore: store,
        client: MockClient(
          (request) async => request.url.path.endsWith('/auth/refresh')
              ? ok({'accessToken': 'new', 'refreshToken': 'rotated'})
              : http.Response('{}', 401),
        ),
      );
      api.onSessionExpired = () => expired++;
      api.setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
      await api.flushSessionStorage();
      store.fail = true;
      await expectLater(
        api.get('/me', authenticated: true),
        throwsA(isA<SessionPersistenceException>()),
      );
      expect(expired, 1);
      expect(api.accessToken, isNull);
      expect(api.refreshToken, isNull);
    },
  );

  test('expired running session clears storage and notifies private state owner once', () async {
    final store = Store('refresh');
    var expired = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.test',
      sessionStore: store,
      client: MockClient((_) async => http.Response('{}', 401)),
    );
    api.onSessionExpired = () => expired++;
    api.setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
    await api.flushSessionStorage();
    await expectLater(
      api.get('/me', authenticated: true),
      throwsA(isA<ApiException>()),
    );
    expect(expired, 1);
    expect(store.token, isNull);
    expect(api.accessToken, isNull);
  });

  test(
    'failed post-profile restoration removes private state before retry',
    () async {
      final session = SessionController(
        auth: Auth('A'),
        delivery: Delivery(),
        onAccountReady: () async {
          throw StateError('failed load');
        },
      );
      await session.initialize();
      expect(session.initialized, false);
      expect(session.restorationError, isNotNull);
      expect(session.isAuthenticated, false);
      expect(session.user, isNull);
      expect(session.dietPreferences, isEmpty);
    },
  );
  test(
    'ordinary refresh network failure does not destroy a renewable session',
    () async {
      final store = Store('refresh');
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        sessionStore: store,
        client: MockClient(
          (request) async => http.Response(
            '{}',
            request.url.path.endsWith('/auth/refresh') ? 503 : 401,
          ),
        ),
      );
      api.setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
      await api.flushSessionStorage();
      await expectLater(
        api.get('/me', authenticated: true),
        throwsA(isA<ApiException>()),
      );
      expect(store.token, 'refresh');
      expect(api.accessToken, 'access');
    },
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  test('restart rotates only the stored refresh token; access token is never persisted', () async {
    final store = Store('old');
    final api = HttpApiClient(
      baseUrl: 'https://api.test/api/v1',
      sessionStore: store,
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/auth/refresh');
        expect(jsonDecode(request.body), {'refreshToken': 'old'});
        return ok({'accessToken': 'access-new', 'refreshToken': 'rotated'});
      }),
    );
    expect(await api.restoreSession(), true);
    expect(api.accessToken, 'access-new');
    expect(store.writes, ['rotated']);
  });
  test('transient restoration failure preserves token for retry; rejection deletes it', () async {
    final store = Store('old');
    var status = 503;
    final api = HttpApiClient(
      baseUrl: 'https://api.test',
      sessionStore: store,
      client: MockClient((_) async => http.Response('{}', status)),
    );
    await expectLater(api.restoreSession(), throwsA(isA<ApiException>()));
    expect(store.token, 'old');
    status = 401;
    expect(await api.restoreSession(), false);
    expect(store.token, isNull);
    expect(api.accessToken, isNull);
  });
  test(
    'late refresh after logout cannot reinstall or persist credentials',
    () async {
      final store = Store('old');
      final reply = Completer<http.Response>();
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        sessionStore: store,
        client: MockClient((_) => reply.future),
      );
      final restore = api.restoreSession();
      final check = expectLater(restore, throwsA(isA<ApiException>()));
      await Future<void>.delayed(Duration.zero);
      api.clearTokens();
      await api.flushSessionStorage();
      reply.complete(ok({'accessToken': 'late', 'refreshToken': 'late'}));
      await check;
      expect(store.token, isNull);
      expect(api.accessToken, isNull);
    },
  );
  test(
    'token writes followed by logout and another login keep the final session',
    () async {
      final store = Store(null);
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        sessionStore: store,
      );
      api.setTokens({'accessToken': 'A', 'refreshToken': 'refresh-A'});
      api.clearTokens();
      api.setTokens({'accessToken': 'B', 'refreshToken': 'refresh-B'});
      await api.flushSessionStorage();
      expect(store.writes, ['refresh-A', null, 'refresh-B']);
    },
  );
  test(
    'storage failure is surfaced rather than claiming durable login',
    () async {
      final store = Store(null)..fail = true;
      final api = HttpApiClient(
        baseUrl: 'https://api.test',
        sessionStore: store,
      );
      api.setTokens({'accessToken': 'A', 'refreshToken': 'refresh-A'});
      await expectLater(
        api.flushSessionStorage(),
        throwsA(isA<SessionPersistenceException>()),
      );
    },
  );
  test('logout erases stored token even if server revocation fails', () async {
    final store = Store(null);
    final api = HttpApiClient(
      baseUrl: 'https://api.test',
      sessionStore: store,
      client: MockClient((_) async => http.Response('{}', 503)),
    );
    api.setTokens({'accessToken': 'A', 'refreshToken': 'refresh-A'});
    await api.flushSessionStorage();
    await expectLater(
      HttpAuthRepository(api).logout(),
      throwsA(isA<ApiException>()),
    );
    expect(store.token, isNull);
    expect(api.accessToken, isNull);
  });
  test('native adapter marker and API scopes prevent restoring deleted or other environment tokens', () async {
    final first = SecureSessionStore('https://one.test');
    final second = SecureSessionStore('https://two.test');
    await first.write('token');
    expect(await first.read(), 'token');
    expect(await second.read(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().any((key) => prefs.get(key).toString().contains('token')),
      false,
    );
    await first.write(null);
    expect(await first.read(), isNull);
  });
  test(
    'device preferences survive restart and diets remain scoped to owner',
    () async {
      final prefs = SessionPreferencesStore('api');
      final a = SessionController(
        auth: Auth('A'),
        delivery: Delivery(),
        localPreferences: prefs,
      );
      await a.initialize();
      a.completeOnboarding();
      a.setLanguage('fr');
      a.toggleDietPreference('Végétarien');
      await prefs.read('device');
      await prefs.read(prefs.accountScope('A'));
      final b = SessionController(
        auth: Auth('B'),
        delivery: Delivery(),
        localPreferences: prefs,
      );
      await b.initialize();
      expect(b.onboardingDone, true);
      expect(b.languageCode, 'fr');
      expect(b.dietPreferences, isEmpty);
      final again = SessionController(
        auth: Auth('A'),
        delivery: Delivery(),
        localPreferences: prefs,
      );
      await again.initialize();
      expect(again.dietPreferences, {'Végétarien'});
      await again.signOut();
      expect(again.dietPreferences, isEmpty);
    },
  );
  testWidgets(
    'bootstrap withholds private tree until restored profile and cart callback finish',
    (tester) async {
      final auth = Auth('A')..restoration = Completer<bool>();
      final cart = Completer<void>();
      final session = SessionController(
        auth: auth,
        delivery: Delivery(),
        onAccountReady: () => cart.future,
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: const SessionBootstrap(
            child: MaterialApp(home: Text('PRIVATE')),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('PRIVATE'), findsNothing);
      auth.restoration!.complete(true);
      await tester.pump();
      await tester.pump();
      expect(find.text('PRIVATE'), findsNothing);
      cart.complete();
      await tester.pumpAndSettle();
      expect(find.text('PRIVATE'), findsOneWidget);
    },
  );
}
