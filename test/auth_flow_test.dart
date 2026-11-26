import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/auth/phone_login_page.dart';
import 'package:miadounou/features/auth/otp_page.dart';
import 'package:miadounou/theme.dart';

import 'dart:convert';

void main() {
  for (final viewport in [(360.0, 1.0), (320.0, 1.0), (360.0, 1.3)]) {
    testWidgets('login error fits ${viewport.$1}px at scale ${viewport.$2}', (
      tester,
    ) async {
      tester.view.physicalSize = Size(viewport.$1, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient(
          (_) async =>
              http.Response('{"challengeId":"test","devOtp":"123456"}', 200),
        ),
      );
      final session = SessionController(
        auth: HttpAuthRepository(api),
        delivery: MockDeliveryRepository(),
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp(
            theme: lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(viewport.$2)),
              child: child!,
            ),
            home: const PhoneLoginPage(),
          ),
        ),
      );
      await tester.enterText(
        find.byKey(const ValueKey('email-login')),
        'alice@example.test',
      );
      await tester.ensureVisible(find.text('Recevoir le code'));
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Aucun code n’a été envoyé'), findsOneWidget);
      expect(find.textContaining('ApiException'), findsNothing);
      expect(find.textContaining('AUTH_DEV_OTP'), findsNothing);
      expect(session.pendingPhone, isNull);
      expect(session.isAuthenticated, isFalse);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox());
      session.dispose();
    });
  }

  for (final channel in ['email', 'sms']) {
    testWidgets('$channel selection sends destination and navigates to OTP', (
      tester,
    ) async {
      Map<String, dynamic>? sent;
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'challengeId': 'test-challenge'}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final session = SessionController(
        auth: HttpAuthRepository(api),
        delivery: MockDeliveryRepository(),
      );
      final router = GoRouter(
        initialLocation: '/connexion',
        routes: [
          GoRoute(
            path: '/connexion',
            builder: (_, _) => const PhoneLoginPage(),
          ),
          GoRoute(
            path: '/otp',
            builder: (_, _) => const Scaffold(body: Text('OTP screen')),
          ),
        ],
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.tap(find.text(channel == 'email' ? 'E-mail' : 'SMS'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(
          ValueKey(channel == 'email' ? 'email-login' : 'phone-login'),
        ),
        channel == 'email' ? 'Alice@Example.com' : '0100000000',
      );
      await tester.ensureVisible(find.text('Recevoir le code'));
      await tester.tap(find.text('Recevoir le code'));
      await tester.pumpAndSettle();
      expect(
        sent,
        channel == 'email'
            ? {'channel': 'email', 'email': 'alice@example.com'}
            : {'phone': '+2250100000000'},
      );
      expect(session.pendingChannel, channel);
      expect(find.text('OTP screen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      session.dispose();
    });
  }
  testWidgets(
    'OTP network failure is displayed and verify button becomes usable again',
    (tester) async {
      final api = HttpApiClient(
        baseUrl: 'https://example.test/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/request')) {
            return http.Response('{"challengeId":"test"}', 200);
          }
          throw http.ClientException('offline');
        }),
      );
      final session = SessionController(
        auth: HttpAuthRepository(api),
        delivery: MockDeliveryRepository(),
      );
      await session.requestOtp('alice@example.com', channel: 'email');
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp(
            theme: lightTheme,
            home: const OtpPage(phone: 'alice@example.com'),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('Vérifier'));
      await tester.pumpAndSettle();
      expect(session.isAuthenticated, isFalse);
      expect(session.authError, isNotNull);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      session.dispose();
    },
  );
}
