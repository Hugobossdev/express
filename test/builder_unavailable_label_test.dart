import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/theme.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'fixtures/mock_repositories.dart';

void main() {
  testWidgets('an unavailable dish says so instead of "missing choices"', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final catalog = CatalogController(MockCatalogRepository())
      ..products = [f.meal().copyWith(available: false)]
      ..state = LoadState.ready;
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: f.ImmediatePrices(),
    );
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    final router = GoRouter(
      initialLocation: '/meal',
      routes: [
        GoRoute(
          path: '/meal',
          builder: (_, s) =>
              const FoodBuilderPage(productId: 'meal', variantId: 'large'),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: catalog),
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider.value(value: session),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    for (
      var i = 0;
      i < 8 && find.text('Continuer').evaluate().isNotEmpty;
      i++
    ) {
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Produit indisponible'), findsWidgets);
    expect(find.text('Choix obligatoires manquants'), findsNothing);
    catalog.dispose();
    cart.dispose();
    session.dispose();
  });
}
