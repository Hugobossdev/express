import 'fixtures/api_fixtures.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/features/catalog/search_page.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';
import 'package:miadounou/nav.dart';

const variants = [
  ProductVariant(id: 'small', label: 'Petite'),
  ProductVariant(
    id: 'large',
    label: 'Grande',
    priceDelta: 1500,
    isDefault: true,
  ),
];
const groups = [
  ModifierGroup(
    id: 'protein',
    title: 'Protéine',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    options: [
      ModifierOption(id: 'beef', label: 'Bœuf', incompatibleWith: ['milk']),
      ModifierOption(id: 'chicken', label: 'Poulet'),
    ],
  ),
  ModifierGroup(
    id: 'sauce',
    title: 'Sauce',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 2,
    options: [
      ModifierOption(id: 'milk', label: 'Sauce lait'),
      ModifierOption(id: 'tomato', label: 'Tomate'),
    ],
  ),
];
Product meal({
  List<ModifierGroup> options = groups,
  List<ProductVariant> sizes = variants,
  CakePolicy? cake,
}) => Product(
  id: 'meal',
  name: 'Repas test',
  shortDescription: '',
  description: '',
  categoryId: 'category',
  basePrice: 3000,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  configurable: true,
  modifierGroups: options,
  variants: sizes,
  cakePolicy: cake,
);
http.Response ok(Object value) => http.Response(
  encodeApiFixture({'data': value}),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class ImmediatePrices extends MockPricingRepository {
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) async => PriceQuote(
    subtotal: items.fold<int>(0, (sum, item) => sum + item.lineTotal),
    deliveryFee: 0,
    serviceFee: 0,
  );
}

class DelayedCart extends MockCartRepository {
  Completer<void>? gate;
  int writes = 0;
  @override
  Future<void> save(List<CartItem> items) async {
    writes++;
    if (gate != null) await gate!.future;
    await super.save(items);
  }
}

void main() {
  test(
    'variant and quantity survive building and editing with their paid price',
    () {
      final b = FoodBuilderController(meal(), variantId: 'large')
        ..setQuantity(3)
        ..setInstructions('Sauce séparée');
      final item = b.buildCartItem();
      expect(item.variantId, 'large');
      expect(item.unitBasePrice, 4500);
      expect(item.lineTotal, 13500);
      final edit = FoodBuilderController(meal(), initialItem: item);
      expect(
        edit.buildCartItem().toJson()..remove('updatedAt'),
        item.toJson()..remove('updatedAt'),
      );
      expect(edit.instructions, 'Sauce séparée');
      expect(edit.quantity, 3);
      edit.setVariant(variants.first);
      expect(edit.unitPrice, 3000);
      b.dispose();
      edit.dispose();
    },
  );
  test(
    'default variant is respected and exhausted variants block purchase',
    () {
      final b = FoodBuilderController(meal());
      expect(b.variant?.id, 'large');
      b.dispose();
      final empty = FoodBuilderController(
        meal(
          sizes: const [
            ProductVariant(id: 'gone', label: 'Épuisée', available: false),
          ],
        ),
      );
      expect(empty.isComplete, isFalse);
      expect(() => empty.buildCartItem(), throwsStateError);
      empty.dispose();
    },
  );
  test('defaults are compatible and required selections can be removed or replaced', () {
    final b = FoodBuilderController(meal());
    expect(b.allSelectedOptionIds, {'beef', 'tomato'});
    expect(b.isComplete, isTrue);
    expect(b.isBlocked(groups[1], groups[1].options[0]), isTrue);
    b.toggle(groups[0], groups[0].options[0]);
    expect(b.isComplete, isFalse);
    b.toggle(groups[0], groups[0].options[1]);
    b.toggle(groups[1], groups[1].options[0]);
    expect(b.isComplete, isTrue);
    expect(b.allSelectedOptionIds, {'chicken', 'milk'});
    b.dispose();
    const single = ModifierGroup(
      id: 'one',
      title: 'Choix',
      selection: ModifierSelection.single,
      min: 1,
      max: 1,
      step: 1,
      options: [
        ModifierOption(id: 'a', label: 'A', incompatibleWith: ['b']),
        ModifierOption(id: 'b', label: 'B'),
      ],
    );
    final choices = ModifierChoices([single])..applyDefaults();
    choices.toggle(single, single.options[1]);
    expect(choices.all, {'b'});
    expect(choices.complete, isTrue);
  });
  test(
    'saved incompatible or unavailable selections cannot be declared complete',
    () {
      final choices = ModifierChoices(
        groups,
        initial: {
          'protein': {'beef'},
          'sauce': {'milk'},
        },
      );
      expect(choices.complete, isFalse);
      choices.toggle(groups[1], groups[1].options[0]);
      expect(choices.inGroup('sauce'), isEmpty);
      const g = ModifierGroup(
        id: 'g',
        title: 'G',
        selection: ModifierSelection.single,
        min: 0,
        max: 1,
        step: 1,
        options: [ModifierOption(id: 'gone', label: 'Gone', available: false)],
      );
      final stale = ModifierChoices(
        [g],
        initial: {
          'g': {'gone'},
        },
      );
      expect(stale.complete, isFalse);
      stale.toggle(g, g.options[0]);
      expect(stale.complete, isTrue);
    },
  );
  test(
    'editing does not mutate the cart until one confirmed replacement',
    () async {
      final repo = MockCartRepository();
      final cart = CartController(cart: repo, pricing: MockPricingRepository());
      await cart.init();
      final original = FoodBuilderController(meal()).buildCartItem();
      await cart.addItem(original);
      final edit = FoodBuilderController(meal(), initialItem: original)
        ..setQuantity(4);
      expect(cart.items.single.quantity, 1);
      await cart.replaceItem(original, edit.buildCartItem());
      expect(cart.items, hasLength(1));
      expect(cart.items.single.id, original.id);
      expect(cart.items.single.quantity, 4);
      await expectLater(
        cart.replaceItem(original, edit.buildCartItem()),
        throwsA(isA<ApiException>()),
      );
      edit.dispose();
      cart.dispose();
    },
  );
  test(
    'current categories produce populated sections, excluding empty categories',
    () async {
      final raw = jsonDecode(
        File(
          'docs/testing/evidence/functional-catalog-20261103/public-catalog-fixture.json',
        ).readAsStringSync(),
      ) as Map;
      final products = raw['data'] as List;
      final categories = {
        for (final p in products) p['category']['id']: p['category'],
      }.values.toList();
      categories.add({'id': 'empty', 'slug': 'empty', 'name': 'Vide'});
      final repo = HttpCatalogRepository(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async =>
              ok(r.url.path.endsWith('/categories') ? categories : products),
        ),
      );
      final catalog = CatalogController(repo);
      await catalog.load();
      // A section is listed only when it holds a dish that can be ordered:
      // the empty category and those with only unavailable dishes are hidden.
      final orderable = {
        for (final p in products)
          if (p['available'] == true) p['category']['id'] as String,
      };
      expect(orderable, isNotEmpty);
      expect(
        catalog.populatedCategories.map((c) => c.id).toSet(),
        catalog.categories
            .where((c) => catalog.byCategory(c.id).any((p) => p.available))
            .map((c) => c.id)
            .toSet(),
      );
      expect(catalog.populatedCategories, hasLength(orderable.length));
      expect(
        catalog.populatedCategories.any((c) => c.slug == 'empty'),
        isFalse,
      );
      catalog.dispose();
    },
  );
  test(
    'cake policy and default variant map from HTTP and survive serialization',
    () async {
      final repo = HttpCatalogRepository(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async => ok([
            {
              'id': 'cake',
              'name': 'Gâteau',
              'basePriceMinor': 12000,
              'metadata': {
                'cakeBuilder': {
                  'minimumLeadHours': 36,
                  'maximumAdvanceDays': 10,
                },
              },
              'variants': [
                {
                  'id': 'v',
                  'name': 'Taille',
                  'priceMinor': 15000,
                  'available': true,
                  'isDefault': true,
                },
              ],
            },
          ]),
        ),
      );
      final p = (await repo.fetchProducts()).single;
      expect(p.isCake, isTrue);
      expect(p.variants.single.isDefault, isTrue);
      expect(Product.fromJson(p.toJson()).cakePolicy?.minimumLeadHours, 36);
      expect(
        Uri.parse(AppRoutes.configure(p, variantId: 'v')).queryParameters,
        {'productId': 'cake', 'variantId': 'v'},
      );
      final now = DateTime.utc(2026, 11, 3);
      expect(
        p.cakePolicy!.allows(now.add(const Duration(hours: 35)), now, 60),
        isFalse,
      );
      expect(
        p.cakePolicy!.allows(now.add(const Duration(hours: 36)), now, 60),
        isTrue,
      );
      expect(
        p.cakePolicy!.allows(now.add(const Duration(days: 11)), now, 60),
        isFalse,
      );
    },
  );
  for (final clear in [false, true]) {
    testWidgets(
      'search ignores stale replies after ${clear ? 'clearing' : 'a newer search'}',
      (tester) async {
        final waiting = <String, Completer<http.Response>>{};
        final repo = HttpCatalogRepository(
          baseUrl: 'https://fixture.test/api/v1',
          client: MockClient((r) {
            final query = r.url.queryParameters['search']!;
            return (waiting[query] = Completer<http.Response>()).future;
          }),
        );
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => CatalogController(repo),
            child: const MaterialApp(home: SearchPage()),
          ),
        );
        await tester.enterText(find.byType(TextField), 'ancien');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.enterText(find.byType(TextField), clear ? '' : 'nouveau');
        await tester.pump(const Duration(milliseconds: 350));
        if (!clear) {
          waiting['nouveau']!.complete(
            ok([
              {'id': 'new', 'name': 'Résultat récent', 'basePriceMinor': 1},
            ]),
          );
          await tester.pumpAndSettle();
        }
        waiting['ancien']!.complete(
          ok([
            {'id': 'old', 'name': 'Résultat obsolète', 'basePriceMinor': 1},
          ]),
        );
        await tester.pumpAndSettle();
        expect(find.text('Résultat obsolète'), findsNothing);
        expect(
          find.text(clear ? 'Suggestions' : 'Résultat récent'),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets(
    'cake form preserves routed product and variant and guides its own policy',
    (tester) async {
      final cake = {
        'id': 'cake',
        'name': 'Gâteau présélectionné',
        'available': true,
        'prepMinutes': 60,
        'modifierGroups': [],
        'metadata': {
          'cakeBuilder': {'minimumLeadHours': 48, 'maximumAdvanceDays': 7},
        },
        'variants': [
          {'id': 'v', 'name': 'Grande taille', 'available': true},
        ],
      };
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async => ok(
            r.url.path.endsWith('/addresses')
                ? []
                : r.url.path.endsWith('/cake')
                ? cake
                : [],
          ),
        ),
      )..setTokens({'accessToken': 'fixture', 'refreshToken': 'fixture'});
      await tester.pumpWidget(
        MaterialApp(
          home: CakeRequestPage(
            api: api,
            initialProductId: 'cake',
            initialVariantId: 'v',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gâteau présélectionné'), findsOneWidget);
      expect(find.text('Grande taille'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Prévoir au moins 48 h'),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('au plus 7 jours'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'canceling a cart edit preserves the line and saving replaces it only once',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = DelayedCart(), prices = ImmediatePrices();
      final cart = CartController(cart: repo, pricing: prices);
      await cart.init();
      final initial = FoodBuilderController(meal(), variantId: 'large')
        ..setQuantity(3)
        ..setInstructions('Garder cette consigne');
      await cart.addItem(initial.buildCartItem());
      repo.writes = 0;
      final catalog = CatalogController(MockCatalogRepository())
        ..products = [meal()]
        ..state = LoadState.ready;
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final router = GoRouter(
        initialLocation: AppRoutes.cart,
        routes: [
          GoRoute(
            path: AppRoutes.cart,
            builder: (c, s) => Consumer<CartController>(
              builder: (c, cart, _) =>
                  Scaffold(body: CartItemCard(item: cart.items.single)),
            ),
          ),
          GoRoute(
            path: '${AppRoutes.builder}/:id',
            builder: (c, s) => FoodBuilderPage(
              productId: s.pathParameters['id']!,
              variantId: s.uri.queryParameters['variantId'],
              cartItemId: s.uri.queryParameters['cartItemId'],
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: catalog),
            ChangeNotifierProvider.value(value: cart),
            ChangeNotifierProvider.value(value: session),
            Provider<PricingRepository>.value(value: prices),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Modifier'));
      await tester.pumpAndSettle();
      expect(repo.writes, 0);
      expect(cart.items.single.quantity, 3);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(cart.items.single.note, 'Garder cette consigne');
      expect(repo.writes, 0);
      await tester.tap(find.text('Modifier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      repo.gate = Completer<void>();
      await tester.tap(find.text('Enregistrer la composition'));
      await tester.pump();
      expect(find.text('Enregistrement…'), findsOneWidget);
      expect(repo.writes, 1);
      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(cart.items, hasLength(1));
      expect(cart.items.single.quantity, 3);
      expect(cart.items.single.variantId, 'large');
      expect(repo.writes, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      catalog.dispose();
      cart.dispose();
      session.dispose();
      initial.dispose();
    },
  );
  testWidgets(
    'Cake routing preserves the selection across the login boundary',
    (tester) async {
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async => ok(
            r.url.path.endsWith('/addresses')
                ? []
                : r.url.path.endsWith('/meal')
                ? {
                    'id': 'meal',
                    'name': 'Gâteau',
                    'available': true,
                    'modifierGroups': [],
                    'metadata': {
                      'cakeBuilder': {'minimumLeadHours': 36},
                    },
                    'variants': [
                      {'id': 'large', 'name': 'Grande', 'available': true},
                    ],
                  }
                : [],
          ),
        ),
      );
      final location = AppRoutes.configure(
        meal(cake: const CakePolicy(minimumLeadHours: 36)),
        variantId: 'large',
      );
      final router = AppRouter.createRouter(
        session: session,
        initialLocation: location,
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: session),
            Provider<HttpApiClient>.value(value: api),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.login);
      expect(session.returnLocation, location);
      api.setTokens({'accessToken': 'fixture', 'refreshToken': 'fixture'});
      session.isAuthenticated = true;
      router.go(session.takeReturnLocation());
      await tester.pumpAndSettle();
      expect(find.byType(CakeRequestPage), findsOneWidget);
      expect(find.text('Grande'), findsOneWidget);
      expect(
        router.routeInformationProvider.value.uri.queryParameters['variantId'],
        'large',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      session.dispose();
    },
  );
  testWidgets(
    'a direct meal-builder link for a cake opens its dedicated request',
    (tester) async {
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      )..isAuthenticated = true;
      final product = meal(cake: const CakePolicy(minimumLeadHours: 36));
      final catalog = CatalogController(MockCatalogRepository())
        ..products = [product]
        ..state = LoadState.ready;
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient(
          (r) async => ok(
            r.url.path.endsWith('/addresses')
                ? []
                : r.url.path.endsWith('/meal')
                ? {
                    'id': 'meal',
                    'name': 'Gâteau',
                    'available': true,
                    'modifierGroups': [],
                    'metadata': {
                      'cakeBuilder': {'minimumLeadHours': 36},
                    },
                    'variants': [
                      {'id': 'large', 'name': 'Grande', 'available': true},
                    ],
                  }
                : [],
          ),
        ),
      )..setTokens({'accessToken': 'fixture', 'refreshToken': 'fixture'});
      final router = AppRouter.createRouter(
        session: session,
        initialLocation: '${AppRoutes.builder}/meal?variantId=large',
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: session),
            ChangeNotifierProvider.value(value: catalog),
            Provider<HttpApiClient>.value(value: api),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        AppRoutes.cakeBuilder,
      );
      expect(find.byType(CakeRequestPage), findsOneWidget);
      expect(find.text('Grande'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      router.dispose();
      catalog.dispose();
      session.dispose();
    },
  );
  testWidgets(
    'cake message text requires the priced message option before any request',
    (tester) async {
      var posts = 0;
      final cake = {
        'id': 'cake',
        'name': 'Gâteau',
        'available': true,
        'prepMinutes': 60,
        'modifierGroups': [
          {
            'id': 'message',
            'title': 'Message',
            'selection': 'single',
            'min': 0,
            'max': 1,
            'options': [
              {
                'id': 'cake_message',
                'label': 'Message personnalisé',
                'available': true,
                'priceDelta': 1000,
              },
            ],
          },
        ],
        'metadata': {
          'cakeBuilder': {
            'minimumLeadHours': 36,
            'messageOptionId': 'cake_message',
          },
        },
      };
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient((r) async {
          if (r.method == 'POST') posts++;
          return ok(
            r.url.path.endsWith('/addresses')
                ? []
                : r.url.path.endsWith('/cake')
                ? cake
                : [],
          );
        }),
      )..setTokens({'accessToken': 'fixture', 'refreshToken': 'fixture'});
      await tester.pumpWidget(
        MaterialApp(
          home: CakeRequestPage(api: api, initialProductId: 'cake'),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextFormField, 'Message sur le gâteau');
      await tester.ensureVisible(field);
      await tester.enterText(field, 'Joyeux anniversaire');
      await tester.ensureVisible(find.text('Envoyer la demande'));
      await tester.tap(find.text('Envoyer la demande'));
      await tester.pumpAndSettle();
      expect(
        find.text('Sélectionne l’option message du gâteau.'),
        findsOneWidget,
      );
      expect(posts, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
