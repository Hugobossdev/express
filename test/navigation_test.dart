import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'fixtures/demo_catalog.dart';
import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/features/catalog/catalog_page.dart';
import 'package:miadounou/features/catalog/categories_page.dart';
import 'package:miadounou/features/startup/language_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

Uri visibleUri(GoRouter router) => router.routeInformationParser
    .restoreRouteInformation(router.routerDelegate.currentConfiguration)!
    .uri;

Future<GoRouter> mountApp(WidgetTester tester, String location) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = AppRouter.createRouter(initialLocation: location);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => CatalogController(MockCatalogRepository())
            ..categories = DemoCatalog.categories
            ..products = DemoCatalog.products()
            ..state = LoadState.ready,
        ),
        ChangeNotifierProvider(
          create: (_) => CartController(
            cart: MockCartRepository(),
            pricing: MockPricingRepository(),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => SessionController(
            auth: MockAuthRepository(),
            delivery: MockDeliveryRepository(),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => OrderController(MockOrderRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) => EngagementController(MockEngagementRepository()),
        ),
      ],
      child: MaterialApp.router(theme: lightTheme, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets(
    'each tab keeps its pages; tapping the current tab returns to its root',
    (tester) async {
      final router = await mountApp(tester, AppRoutes.explore);
      await tester.tap(find.text(DemoCatalog.categories.first.name));
      await tester.pumpAndSettle();
      expect(find.byType(CatalogPage), findsOneWidget);
      // The tab bar stays while browsing the catalogue.
      expect(find.text('Accueil'), findsOneWidget);

      await tester.tap(find.text('Accueil'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.home);

      await tester.tap(find.text('Explorer'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.catalog);
      expect(find.byType(CatalogPage), findsOneWidget);

      await tester.tap(find.text('Explorer'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.explore);
      expect(find.byType(CategoriesPage), findsOneWidget);
    },
  );

  testWidgets(
    'category and search clicks update URL and return to their source',
    (tester) async {
      final router = await mountApp(tester, AppRoutes.explore);
      final category = DemoCatalog.categories.first;
      await tester.tap(find.text(category.name));
      await tester.pumpAndSettle();
      expect(find.byType(CatalogPage), findsOneWidget);
      expect(visibleUri(router).path, AppRoutes.catalog);
      expect(visibleUri(router).queryParameters['categorie'], category.id);
      await tester.tap(find.byIcon(Icons.search).first);
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.search);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).queryParameters['categorie'], category.id);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(find.byType(CategoriesPage), findsOneWidget);
      expect(visibleUri(router).path, AppRoutes.explore);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final location in [AppRoutes.catalog, AppRoutes.search]) {
    testWidgets('direct $location link has working return without history', (
      tester,
    ) async {
      final router = await mountApp(tester, location);
      expect(router.canPop(), isFalse);
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.explore);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('feature page return icon is an actionable button', (
    tester,
  ) async {
    final router = await mountApp(tester, AppRoutes.aiAssistant);
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(visibleUri(router).path, AppRoutes.account);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'saving account language returns to account without restarting setup',
    (tester) async {
      // The account entry is hidden while French is the only language; the
      // screen keeps its behaviour for when the first translation ships.
      final router = await mountApp(
        tester,
        '${AppRoutes.language}?mode=preferences',
      );
      expect(find.byType(LanguagePage), findsOneWidget);
      expect(visibleUri(router).queryParameters['mode'], 'preferences');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(visibleUri(router).path, AppRoutes.account);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('account hides features that are not ready for launch', (
    tester,
  ) async {
    await mountApp(tester, AppRoutes.account);
    const hidden = [
      'Parrainage',
      'Commande de groupe',
      'Commande par texte',
      'Préférences alimentaires',
      'Langue',
      // Removed on 26/11: no reminder is ever sent, no subscription is ever paid.
      'Rappels repas',
      'Abonnements repas',
    ];
    // Lists build lazily: check the top, then again once scrolled down.
    void expectHidden() {
      for (final label in hidden) {
        expect(find.text(label), findsNothing, reason: label);
      }
    }

    expectHidden();
    expect(find.text('Coupons et offres'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Confidentialité et sécurité'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expectHidden();
    expect(find.text('Idées selon mon budget'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('onboarding language still continues to delivery zone', (
    tester,
  ) async {
    final router = await mountApp(tester, AppRoutes.language);
    await tester.tap(find.text('Continuer'));
    await tester.pumpAndSettle();
    expect(visibleUri(router).path, AppRoutes.zone);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('budget ideas open the size picker instead of adding directly', (
    tester,
  ) async {
    await mountApp(tester, AppRoutes.aiAssistant);
    await tester.pumpAndSettle();
    final tile = find.ancestor(
      of: find.text('Brochettes de poulet'),
      matching: find.byType(ListTile),
    );
    await tester.ensureVisible(tile);
    await tester.tap(find.descendant(of: tile, matching: find.text('Ajouter')));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsOneWidget);
    final cart = Provider.of<CartController>(
      tester.element(find.byType(QuickAddSheet)),
      listen: false,
    );
    expect(cart.count, 0);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('view cart action works after quick-add sheet is disposed', (
    tester,
  ) async {
    final router = await mountApp(tester, AppRoutes.explore);
    final product = DemoCatalog.products().firstWhere(
      (p) => p.available && !p.configurable,
    );
    QuickAddSheet.show(tester.element(find.byType(CategoriesPage)), product);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Ajouter au panier'));
    await tester.tap(find.text('Ajouter au panier'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsNothing);
    await tester.tap(find.text('Voir'));
    await tester.pumpAndSettle();
    expect(visibleUri(router).path, AppRoutes.cart);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Explorer keeps a long one-word category name whole', (
    tester,
  ) async {
    await mountApp(tester, AppRoutes.explore);
    tester.view.physicalSize = const Size(320, 1000);
    await tester.pumpAndSettle();
    final name = find.text('Accompagnements');
    await tester.ensureVisible(name);
    final paragraph = tester.renderObject<RenderParagraph>(name);
    // One line, neither broken mid-word nor cut with an ellipsis.
    expect(paragraph.size.height, lessThan(30));
    expect(paragraph.didExceedMaxLines, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a catalogue card opens its dish page with the photo flight', (
    tester,
  ) async {
    final router = await mountApp(tester, AppRoutes.catalog);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Burger Express'));
    await tester.pumpAndSettle();
    expect(visibleUri(router).path, '${AppRoutes.product}/p_burger_express');
    // The card and the page share one tag: no clash, no orphan.
    expect(
      tester.widget<Hero>(find.byType(Hero).last).tag,
      'catalogue-p_burger_express',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
