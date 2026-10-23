import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/home/home_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

Product product(
  String id, {
  String category = 'server/category+1',
  String badge = 'none',
  List<String> tags = const [],
  bool available = true,
}) => Product.fromJson({
  ...DemoCatalog.products().first.toJson(),
  'id': id,
  'name': id,
  'categoryId': category,
  'badge': badge,
  'tags': tags,
  'configurable': false,
  'available': available,
});
CatalogController catalog() => CatalogController(MockCatalogRepository());
void main() {
  testWidgets('real banner fits narrow screen with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(child: PromoBannerCarousel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Voir la carte'), findsOneWidget);
  });

  test(
    'unmarked catalog never invents popularity, novelty or bestseller status',
    () {
      final c = catalog()..products = [product('ordinary')];
      expect(c.popular, isEmpty);
      expect(c.novelties, isEmpty);
      expect(c.bestSellers, isEmpty);
      c.products = [
        product('popular', badge: 'populaire'),
        product('new', badge: 'nouveau'),
        product('best', badge: 'bestSeller'),
        product('tagged', tags: ['populaire']),
      ];
      expect(c.popular.map((p) => p.id), ['popular', 'tagged']);
      expect(c.novelties.single.id, 'new');
      expect(c.bestSellers.single.id, 'best');
    },
  );
  test('server category ids and unmatched products are retained without demo mapping', () {
    final c = catalog()
      ..categories = [
        const Category(
          id: 'server/category+1',
          name: 'Menu du jour',
          imageAsset: '',
          tagline: '',
        ),
      ]
      ..products = [product('known'), product('other', category: 'unlisted')];
    expect(c.byCategory('server/category+1').single.id, 'known');
    expect(c.uncategorized.single.id, 'other');
    c.categories = [];
    expect(c.uncategorized.length, 2);
  });
  test('fast preparation selection excludes unavailable products', () {
    final c = catalog()
      ..products = [product('off', available: false), product('on')];
    expect(c.recommended.map((p) => p.id), ['on']);
  });
  testWidgets(
    'real home uses server categories, truthful labels and matching navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = catalog()
        ..state = LoadState.ready
        ..categories = [
          const Category(
            id: 'server/category+1',
            name: 'Menu du jour',
            imageAsset: '',
            tagline: '',
          ),
        ]
        ..products = [product('Produit serveur')];
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      Uri? opened;
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomePage()),
          GoRoute(
            path: AppRoutes.catalog,
            builder: (_, state) {
              opened = state.uri;
              return const Scaffold(body: Text('Catalogue cible'));
            },
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: c),
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: session),
          ],
          child: MaterialApp.router(theme: lightTheme, routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Menu du jour'), findsWidgets);
      expect(find.text('Populaires'), findsNothing);
      expect(find.text('Nouveautés'), findsNothing);
      expect(find.text('Best-sellers'), findsNothing);
      expect(find.text('Livraison offerte sur le Plateau'), findsNothing);
      expect(find.text('Découvre notre carte'), findsOneWidget);
      expect(find.text('Préparations les plus rapides'), findsOneWidget);
      await tester.ensureVisible(find.text('Voir tout'));
      await tester.tap(find.text('Voir tout'));
      await tester.pumpAndSettle();
      expect(opened?.queryParameters['categorie'], 'server/category+1');
    },
  );
}
