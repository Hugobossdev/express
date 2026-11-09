import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/firebase_options.dart';
import 'package:miadounou/main.dart' as app;

void main() {
  test('business demo data cannot be enabled by a build flag', () {
    expect(AppEnvironment.useDemoData, isFalse);
  });
  test('release requires TLS and debug restricts cleartext hosts', () {
    expect(AppEnvironment.isHttpUrl('http://api.example.test/api/v1'), isFalse);
    expect(AppEnvironment.isHttpUrl('http://127.0.0.1:3000', release: true), isFalse);
    expect(AppEnvironment.isHttpUrl('http://10.0.2.2:3000', release: false), isTrue);
    expect(AppEnvironment.isHttpUrl('https://api.example.test', release: true), isTrue);
  });
  test('explicit development host remains forbidden in release', () {
    const host = AppEnvironment.devApiHost;
    if (host.isEmpty) return;
    expect(AppEnvironment.isHttpUrl('http://$host:3000', release: false), isTrue);
    expect(AppEnvironment.isHttpUrl('http://$host:3000', release: true), isFalse);
    expect(AppEnvironment.isHttpUrl('http://$host.evil.test:3000', release: false), isFalse);
  });
  test('API and Firebase configuration have no embedded fallback', () {
    expect(
      AppEnvironment.apiBaseUrl,
      const String.fromEnvironment('API_BASE_URL'),
    );
    expect(
      AppEnvironment.fcmWebVapidKey,
      const String.fromEnvironment('FCM_WEB_VAPID_KEY'),
    );
    expect(
      DefaultFirebaseOptions.web.apiKey,
      const String.fromEnvironment('FIREBASE_WEB_API_KEY'),
    );
    expect(
      DefaultFirebaseOptions.web.projectId,
      const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    );
  });

  test('only absolute HTTP service addresses are accepted', () {
    expect(AppEnvironment.isHttpUrl(''), isFalse);
    expect(AppEnvironment.isHttpUrl('/api/v1'), isFalse);
    expect(AppEnvironment.isHttpUrl('javascript:alert(1)'), isFalse);
    expect(
      AppEnvironment.isHttpUrl('https://user:secret@example.test'),
      isFalse,
    );
    expect(AppEnvironment.isHttpUrl('http://localhost:3000/api/v1'), isTrue);
    expect(AppEnvironment.isHttpUrl('https://api.example.test/api/v1'), isTrue);
  });

  testWidgets('missing API configuration stops before starting services', (
    tester,
  ) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(
      find.textContaining('L’application est temporairement indisponible'),
      findsOneWidget,
    );
    expect(find.textContaining('API_BASE_URL'), findsNothing);
    expect(find.textContaining('.env'), findsNothing);
    expect(find.textContaining('--dart-define'), findsNothing);
  }, skip: AppEnvironment.apiConfigured || AppEnvironment.useDemoData);
}
