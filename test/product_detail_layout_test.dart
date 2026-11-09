import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/features/catalog/product_detail_page.dart';
import 'package:miadounou/theme.dart';

import 'corrections_ui_test.dart' as visual;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));

  for (final width in [320.0, 360.0, 768.0]) {
    for (final configurable in [false, true]) {
      testWidgets('product metadata fits $width, configurable=$configurable', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final product = Product(
          id: 'layout-fixture',
          name: 'Plat de test',
          shortDescription: 'Recette de test pour la mise en page.',
          description: 'Fixture locale, aucun appel réseau.',
          categoryId: 'test',
          basePrice: 3500,
          imageAsset: '',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          configurable: configurable,
        );
        final catalog = CatalogController(MockCatalogRepository())
          ..products = [product]
          ..state = LoadState.ready;
        addTearDown(catalog.dispose);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: catalog,
            child: RepaintBoundary(
              key: boundary,
              child: MaterialApp(
                theme: lightTheme,
                home: ProductDetailPage(productId: product.id),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final label in [
          'Préparation · 20 min',
          configurable ? 'Composable' : 'Plat à la carte',
        ]) {
          final rect = tester.getRect(find.text(label));
          expect(rect.left, greaterThanOrEqualTo(16));
          expect(rect.right, lessThanOrEqualTo(width - 16));
        }
        // Preparation time appears once, not twice.
        expect(find.textContaining('20 min'), findsOneWidget);
        expect(find.text('Cuisine maison'), findsNothing);
        expect(find.text('Recette signature'), findsNothing);
        if (const bool.fromEnvironment('CAPTURE_PRODUCT_LAYOUT')) {
          await tester.runAsync(() async {
            final render =
                boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await render.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File(
              'docs/testing/evidence/product-layout-20261102/'
              '${width.toInt()}-${configurable ? 'composable' : 'signature'}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      });
    }
  }
}
