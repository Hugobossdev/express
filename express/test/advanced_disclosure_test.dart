import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/engagement_models.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/features/upcoming/feature_pages.dart';

class Interpreter extends MockEngagementRepository {
  @override
  Future<AssistantInterpretation> interpretOrder(String text) async =>
      AssistantInterpretation(
        items: [
          for (var i = 0; i < 2; i++)
            AssistantOrderItem(
              productId: DemoCatalog.products()[i].id,
              quantity: i + 2,
              requiresConfiguration: true,
            ),
        ],
        unmatched: ['inconnu'],
        ambiguous: [],
        requiresConfirmation: true,
      );
}

void main() {
  testWidgets(
    'text interpretation shows every product and quantity without a pretend microphone',
    (tester) async {
      final catalog = CatalogController(MockCatalogRepository())
        ..products = DemoCatalog.products();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider(
              create: (_) => EngagementController(Interpreter()),
            ),
          ],
          child: const MaterialApp(home: VoiceOrderPage()),
        ),
      );
      expect(find.text('Parler'), findsNothing);
      expect(
        find.textContaining('La transcription audio est indisponible'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'deux produits');
      await tester.tap(find.text('Interpréter le texte'));
      await tester.pumpAndSettle();
      expect(find.text('2 × ${catalog.products[0].name}'), findsOneWidget);
      expect(find.text('3 × ${catalog.products[1].name}'), findsOneWidget);
      expect(find.textContaining('Non reconnu : inconnu'), findsOneWidget);
    },
  );
}
