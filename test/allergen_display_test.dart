import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/features/catalog/product_detail_page.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/mock_repositories.dart';

/// Allergènes facultatifs (décision du 24/11/2026) : aucune mention quand rien
/// n'est déclaré, la liste seule sinon. Données synthétiques.
Product _dish(List<String> allergens, {bool verified = false}) => Product(
  id: 'allergen-fixture',
  name: 'Plat de test',
  shortDescription: 'Fixture locale.',
  description: 'Aucun appel réseau.',
  categoryId: 'test',
  basePrice: 3500,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  allergens: allergens,
  provenance: DataProvenance(allergensStatus: verified ? 'VERIFIED' : 'UNVERIFIED'),
);

Future<void> _pump(WidgetTester tester, Product product, Widget page) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final catalog = CatalogController(MockCatalogRepository())
    ..products = [product]
    ..state = LoadState.ready;
  addTearDown(catalog.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: catalog,
      child: MaterialApp(
        theme: lightTheme,
        home: Scaffold(body: page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectNoWarning() {
  expect(find.textContaining('llergènes à confirmer'), findsNothing);
  expect(find.textContaining('confirmation à la cuisine'), findsNothing);
  expect(find.textContaining('trace'), findsNothing);
  expect(find.textContaining('non vérifiée'), findsNothing);
  expect(find.textContaining('sans allerg'), findsNothing);
}

void main() {
  for (final screen in ['fiche', 'ajout rapide']) {
    Widget page(Product p) => screen == 'fiche'
        ? ProductDetailPage(productId: p.id)
        : QuickAddSheet(product: p);

    testWidgets('$screen : rien quand aucun allergène n’est déclaré', (
      tester,
    ) async {
      final p = _dish(const []);
      await _pump(tester, p, page(p));
      expect(find.textContaining('llergène'), findsNothing);
      _expectNoWarning();
    });

    testWidgets('$screen : liste non vérifiée signalée comme telle (FB-04)', (
      tester,
    ) async {
      final p = _dish(const ['Lait', 'Arachides']);
      await _pump(tester, p, page(p));
      expect(find.textContaining('Lait, Arachides'), findsOneWidget);
      expect(find.textContaining('Liste non vérifiée'), findsOneWidget);
      expect(find.textContaining('sans allerg'), findsNothing);
    });

    testWidgets('$screen : la liste quand des allergènes sont déclarés', (
      tester,
    ) async {
      final p = _dish(const ['Lait', 'Arachides'], verified: true);
      await _pump(tester, p, page(p));
      expect(find.text('Allergènes'), findsOneWidget);
      expect(find.textContaining('Lait, Arachides'), findsOneWidget);
      _expectNoWarning();
    });
  }
}
