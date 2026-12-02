import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/account/contact_change_page.dart';
import 'package:miadounou/features/account/sessions_page.dart';
import 'package:miadounou/features/auth/otp_page.dart';
import 'package:miadounou/features/account/settings_pages.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/mock_repositories.dart';

AppUser customer({String phone = '', String? email = 'awa@example.test'}) =>
    AppUser(
      id: 'customer',
      fullName: 'Awa Koné',
      phone: phone,
      email: email,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

Future<SessionController> mount(
  WidgetTester tester,
  Widget page, {
  MockAuthRepository? auth,
}) async {
  final repository = auth ?? MockAuthRepository();
  final session =
      SessionController(auth: repository, delivery: MockDeliveryRepository())
        ..isAuthenticated = true
        ..user = customer();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: repository),
        ChangeNotifierProvider.value(value: session),
      ],
      child: MaterialApp(theme: lightTheme, home: page),
    ),
  );
  await tester.pumpAndSettle();
  return session;
}

void main() {
  tearDown(() => MockFailureSwitches.offline = false);

  testWidgets('profile shows sign-in identifiers as facts, not fields', (
    tester,
  ) async {
    await mount(tester, const ProfilePage());
    expect(find.byType(TextFormField), findsOneWidget);
    expect(find.text('E-mail vérifié'), findsOneWidget);
    expect(find.text('awa@example.test'), findsOneWidget);
    // Signed in by e-mail: no empty phone row.
    expect(find.text('Téléphone vérifié'), findsNothing);
    expect(find.textContaining('optionnel'), findsNothing);
  });

  testWidgets('profile name follows the server limits', (tester) async {
    await mount(tester, const ProfilePage());
    await tester.enterText(find.byKey(const ValueKey('profile-name')), 'A');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(find.text('Nom : 2 caractères minimum.'), findsOneWidget);
  });

  testWidgets('connected devices: list, sign out another device', (
    tester,
  ) async {
    final auth = MockAuthRepository();
    await mount(tester, const SessionsPage(), auth: auth);
    expect(find.text('Cet appareil'), findsOneWidget);
    expect(find.byKey(const ValueKey('session-session-other')), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('session-session-other')),
        matching: find.text('Déconnecter'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Déconnecter').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('session-session-other')), findsNothing);
    expect(auth.sessions.map((s) => s.id), ['session-current']);
    expect(find.text('Appareil déconnecté.'), findsOneWidget);
  });

  testWidgets('connected devices: offline shows a retry', (tester) async {
    MockFailureSwitches.offline = true;
    await mount(tester, const SessionsPage());
    expect(find.text('Chargement impossible'), findsOneWidget);
    MockFailureSwitches.offline = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Cet appareil'), findsOneWidget);
  });

  test('sessions are read from and revoked on the real endpoints', () async {
    final calls = <http.Request>[];
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        calls.add(request);
        final data = request.method == 'GET'
            ? [
                {
                  'id': 'a1b2',
                  'createdAt': '2026-11-30T09:00:00.000Z',
                  'updatedAt': '2026-12-02T08:00:00.000Z',
                  'expiresAt': '2026-12-30T09:00:00.000Z',
                  'current': true,
                },
              ]
            : {'success': true};
        return http.Response(jsonEncode({'data': data}), 200);
      }),
    )..setTokens({'accessToken': 'synthetic', 'refreshToken': 'r'});
    final repository = HttpAuthRepository(api);
    final sessions = await repository.fetchSessions();
    expect(sessions.single.current, isTrue);
    expect(sessions.single.lastActiveAt, DateTime.utc(2026, 12, 2, 8));
    await repository.revokeSession('a1b2');
    expect(calls.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/v1/me/sessions',
      'DELETE /api/v1/me/sessions/a1b2',
    ]);
    expect(calls.last.headers['Authorization'], 'Bearer synthetic');
  });

  testWidgets('connected devices need a signed-in customer', (tester) async {
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    final router = AppRouter.createRouter(
      initialLocation: AppRoutes.sessions,
      session: session,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AuthRepository>.value(value: MockAuthRepository()),
          ChangeNotifierProvider.value(value: session),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      router.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.login,
    );
    expect(session.returnLocation, AppRoutes.sessions);
  });

  test('contact change and avatar use the real endpoints', () async {
    final calls = <http.Request>[];
    final profile = {
      'id': 'customer',
      'displayName': 'Awa',
      'phone': '+22997000001',
      'email': 'new@example.test',
      'avatarFileId': null,
    };
    final api = HttpApiClient(
      baseUrl: 'https://example.test/api/v1',
      client: MockClient((request) async {
        calls.add(request);
        final path = request.url.path;
        Object? data = profile;
        var status = 200;
        if (path.endsWith('/contact/otp/request')) {
          data = {'challengeId': 'c1', 'expiresIn': 300};
        } else if (path.endsWith('/me/avatar')) {
          status = 404;
          data = null;
        }
        return http.Response(
          jsonEncode(
            status == 200
                ? {'data': data}
                : {
                    'error': {'code': 'NOT_FOUND', 'message': 'Aucune photo.'},
                  },
          ),
          status,
        );
      }),
    )..setTokens({'accessToken': 'synthetic', 'refreshToken': 'r'});
    final repository = HttpAuthRepository(api);
    expect(
      await repository.requestContactChange(
        ' New@Example.test ',
        channel: 'email',
      ),
      const Duration(seconds: 300),
    );
    final saved = await repository.verifyContactChange('123456');
    expect(saved.email, 'new@example.test');
    expect(jsonDecode(calls[0].body), {
      'channel': 'email',
      'email': 'new@example.test',
    });
    expect(jsonDecode(calls[1].body), {'challengeId': 'c1', 'code': '123456'});
    // The challenge is single use on the client too.
    await expectLater(
      repository.verifyContactChange('123456'),
      throwsA(isA<ApiException>()),
    );
    await repository.updateAvatar(null);
    expect(calls.last.method, 'PATCH');
    expect(jsonDecode(calls.last.body), {'avatarFileId': null});
    expect(await repository.fetchAvatarUrl(), isNull);
    expect(calls.map((r) => r.url.path), [
      '/api/v1/me/contact/otp/request',
      '/api/v1/me/contact/otp/verify',
      '/api/v1/me',
      '/api/v1/me/avatar',
    ]);
    expect(
      calls.every((r) => r.headers['Authorization'] == 'Bearer synthetic'),
      isTrue,
    );
  });

  testWidgets(
    'contact change: code to the new e-mail, tries left, then saved',
    (tester) async {
      final auth = MockAuthRepository();
      final session = await mount(
        tester,
        const ContactChangePage(email: true),
        auth: auth,
      );
      await tester.enterText(
        find.byKey(const ValueKey('contact-email')),
        'nouveau@example.test',
      );
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(auth.pendingContact, ('nouveau@example.test', 'email'));
      expect(find.textContaining('Valable encore'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('contact-code')),
        '111111',
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(
        find.text('Code incorrect ou expiré. Encore 4 essais.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const ValueKey('contact-code')),
        MockAuthRepository.demoOtp,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(session.user!.email, 'nouveau@example.test');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'profile offers to add a missing phone and change the e-mail and photo',
    (tester) async {
      await mount(tester, const ProfilePage());
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('contact-phone')))
            .child,
        isA<Text>().having((t) => t.data, 'label', 'Ajouter'),
      );
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('contact-email')))
            .child,
        isA<Text>().having((t) => t.data, 'label', 'Modifier'),
      );
      expect(find.text('Ajouter une photo'), findsOneWidget);
      expect(find.byKey(const ValueKey('avatar-remove')), findsNothing);
    },
  );

  testWidgets('removing the photo clears it on the account', (tester) async {
    final auth = MockAuthRepository();
    final session = await mount(tester, const ProfilePage(), auth: auth);
    // Through the real controller path: the fixture marks a stored photo.
    final saving = session.setAvatar([1, 2, 3]);
    await tester.pump(const Duration(milliseconds: 500));
    await saving;
    expect(session.user!.avatarFileId, 'avatar-test');
    // shortcut: the signed link is null in tests, so the initials stay shown.
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('avatar-remove')));
    await tester.pumpAndSettle();
    expect(session.user!.avatarFileId, isNull);
    expect(find.text('Photo retirée.'), findsOneWidget);
  });

  for (final (name, page) in [
    ('profile', const ProfilePage()),
    ('devices', const SessionsPage()),
    ('code', const OtpPage()),
    ('contact', const ContactChangePage(email: false)),
  ]) {
    testWidgets('$name fits 320 px at 130 % text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final session = await mount(tester, page);
      if (page is OtpPage) {
        await tester.runAsync(
          () => session.requestOtp('awa@example.test', channel: 'email'),
        );
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
