import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/auth/phone_login_page.dart';
import 'package:miadounou/features/auth/otp_page.dart';
import 'package:miadounou/theme.dart';

import 'dart:convert';

void main() {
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
      await tester.tap(find.text(channel == 'email' ? 'Email' : 'SMS'));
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

