// Device smoke test against a real Core API:
// flutter test integration_test -d <device> --dart-define-from-file=.env \
//   --dart-define=API_BASE_URL=http://localhost:3000/api/v1   (after adb reverse tcp:3000 tcp:3000)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:miadounou/main.dart' as app;

Future<void> settle(WidgetTester tester, [int seconds = 3]) async {
  // Not pumpAndSettle: looping animations and network would keep it from settling.
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tabs and Food Builder open without errors', (tester) async {
    await app.main();
    await settle(tester, 8);
    expect(find.text('Accueil'), findsWidgets, reason: 'shell not shown');
    expect(find.textContaining('temporairement indisponible'), findsNothing);

    for (final tab in ['Explorer', 'Panier', 'Commandes', 'Compte', 'Accueil']) {
      await tester.tap(find.text(tab).last);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'exception on $tab');
      debugPrint('SMOKE OK tab $tab');
    }

    final compose = find.text('Composer');
    expect(compose, findsWidgets, reason: 'home has no Composer CTA');
    await tester.tap(compose.first);
    await settle(tester, 5);
    expect(tester.takeException(), isNull, reason: 'exception in builder');
    expect(find.byType(Scaffold), findsWidgets);
    debugPrint('SMOKE OK builder');
  });
}
