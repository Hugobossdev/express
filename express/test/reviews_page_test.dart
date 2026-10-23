import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/features/support/support_pages.dart';

void main() {
  testWidgets('Reviews never claim publication without a backend', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ReviewsPage()));

    expect(find.text('Avis vérifiés'), findsNothing);
    expect(find.text('Publier mon avis'), findsNothing);
    if (!AppEnvironment.useDemoData) {
      expect(
        find.text('Les avis ne sont pas encore disponibles'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.text('Aïcha K.'), findsNothing);
      expect(find.text('Exemples d’avis — démonstration'), findsNothing);
    } else {
      expect(find.text('Exemples d’avis — démonstration'), findsOneWidget);
      expect(find.text('Aïcha K.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Mon commentaire de test');
      await tester.ensureVisible(find.text('Simuler un avis'));
      await tester.tap(find.text('Simuler un avis'));
      await tester.pump();
      expect(
        find.text('Démonstration : avis simulé, non publié.'),
        findsOneWidget,
      );
      expect(find.text('Merci ! Avis enregistré.'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });
}
