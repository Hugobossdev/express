import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/theme.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'fixtures/mock_repositories.dart';

const _fromage = ModifierOption(
  id: 'fromage',
  label: 'Fromage',
  priceDelta: 500,
  maxQuantity: 3,
);
const _groups = [
  ModifierGroup(
    id: 'protein',
    title: 'Protéine',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    options: [
      ModifierOption(id: 'beef', label: 'Bœuf'),
      ModifierOption(id: 'chicken', label: 'Poulet', isDefault: true),
    ],
  ),
  ModifierGroup(
    id: 'cuisson',
    title: 'Cuisson',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 2,
    visibleWhen: ['beef'],
    options: [
      ModifierOption(id: 'saignant', label: 'Saignant'),
      ModifierOption(id: 'bien', label: 'Bien cuit'),
    ],
  ),
  ModifierGroup(
    id: 'extras',
    title: 'Extras',
    selection: ModifierSelection.multiple,
    min: 0,
    max: 3,
    step: 3,
    options: [_fromage],
  ),
];

Product _plat({bool removals = true}) => Product(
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
  modifierGroups: _groups,
  removableIngredients: removals
      ? const [
          RemovableIngredient(id: 'tomate', label: 'Tomate'),
          RemovableIngredient(id: 'oignon', label: 'Oignon'),
        ]
      : const [],
);

Future<CartController> _pump(
  WidgetTester tester,
  Product product, {
  String? cartItemId,
  CartItem? existing,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final catalog = CatalogController(MockCatalogRepository())
    ..products = [product]
    ..state = LoadState.ready;
  final cart = CartController(
    cart: MockCartRepository(),
    pricing: f.ImmediatePrices(),
  );
  if (existing != null) await cart.addItem(existing);
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  );
  final router = GoRouter(
    initialLocation: '/meal',
    routes: [
      GoRoute(
        path: '/meal',
        builder: (_, _) =>
            FoodBuilderPage(productId: 'meal', cartItemId: cartItemId),
      ),
      GoRoute(path: '/cart', builder: (_, _) => const Text('PANIER')),
      GoRoute(path: '/', builder: (_, _) => const Text('HOME')),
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
  return cart;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Finder _sem(String label) => find.bySemanticsLabel(label);

void main() {
  testWidgets('counter caps, recap shows 2× and the line amount', (t) async {
    await _pump(t, _plat());
    await _tap(t, find.text('Continuer')); // protein -> extras (cuisson hidden)
    expect(find.text('jusqu\'à 3'), findsOneWidget);
    await _tap(t, _sem('Augmenter Fromage'));
    await _tap(t, _sem('Augmenter Fromage'));
    expect(find.bySemanticsLabel(RegExp('Fromage : 2')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Fromage : 2')), findsWidgets);
    expect(find.textContaining('2× Fromage'), findsOneWidget);
    expect(find.textContaining('+ 1 000 FCFA'), findsOneWidget);
  });

  testWidgets('conditional group appears with Bœuf and its choices clear', (
    t,
  ) async {
    await _pump(t, _plat());
    await _tap(t, find.text('Continuer'));
    expect(find.text('Cuisson'), findsNothing);
    await _tap(t, find.text('Retour'));
    await _tap(t, find.text('Bœuf'));
    await _tap(t, find.text('Continuer'));
    expect(find.text('Cuisson'), findsWidgets);
    await _tap(t, find.text('Retour'));
    await _tap(t, find.text('Poulet'));
    expect(find.text('Choix de cuisson retirés (Saignant)'), findsOneWidget);
  });

  testWidgets('removals section only when the dish has some', (t) async {
    await _pump(t, _plat(removals: false));
    await _tap(t, find.text('Continuer'));
    await _tap(t, find.text('Continuer'));
    expect(find.text('Retirer des ingrédients (gratuit)'), findsNothing);
  });

  testWidgets('removal and quantity reach the cart and are restored', (
    t,
  ) async {
    final cart = await _pump(t, _plat());
    await _tap(t, find.text('Continuer'));
    await _tap(t, _sem('Augmenter Fromage'));
    await _tap(t, _sem('Augmenter Fromage'));
    await _tap(t, find.text('Continuer'));
    expect(find.text('Retirer des ingrédients (gratuit)'), findsOneWidget);
    await _tap(t, find.widgetWithText(FilterChip, 'Tomate'));
    expect(find.textContaining('Sans Tomate'), findsOneWidget);
    await _tap(t, find.text('Ajouter au panier'));
    final item = cart.items.single;
    expect(item.removals.map((r) => r.id), ['tomate']);
    expect(
      item.modifiers.firstWhere((m) => m.optionId == 'fromage').quantity,
      2,
    );
    expect(item.modifiersTotal, 1000);

    final restored = FoodBuilderController(_plat(), initialItem: item);
    expect(restored.removals, {'tomate'});
    expect(restored.quantityOf('fromage'), 2);
    expect(restored.buildCartItem().removals.map((r) => r.id), ['tomate']);
    expect(restored.modifiersTotal, 1000);
  });

  testWidgets('a dish with only removable ingredients can be composed', (
    t,
  ) async {
    final cart = await _pump(
      t,
      Product(
        id: 'meal',
        name: 'Salade',
        shortDescription: '',
        description: '',
        categoryId: 'category',
        basePrice: 3000,
        imageAsset: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        configurable: true,
        removableIngredients: const [
          RemovableIngredient(id: 'tomate', label: 'Tomate'),
        ],
      ),
    );
    expect(find.text('Composition indisponible'), findsNothing);
    await _tap(t, find.widgetWithText(FilterChip, 'Tomate'));
    await _tap(t, find.text('Ajouter au panier'));
    expect(cart.items.single.removals.map((r) => r.id), ['tomate']);
  });

  testWidgets('quick add is refused when a required group exists', (t) async {
    final catalog = CatalogController(MockCatalogRepository())
      ..state = LoadState.ready;
    final product = Product(
      id: 'meal',
      name: 'Repas test',
      shortDescription: '',
      description: '',
      categoryId: 'category',
      basePrice: 3000,
      imageAsset: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      modifierGroups: _groups,
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, _) => TextButton(
            onPressed: () => QuickAddSheet.show(c, product),
            child: const Text('GO'),
          ),
        ),
        GoRoute(
          path: '/food-builder/:id',
          builder: (_, _) => const Text('CFG'),
        ),
      ],
    );
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: catalog,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await _tap(t, find.text('GO'));
    expect(find.text('CFG'), findsOneWidget);
  });

  testWidgets(
    'quick add stays allowed when the only required group is hidden',
    (t) async {
      final catalog = CatalogController(MockCatalogRepository())
        ..state = LoadState.ready;
      final product = Product(
        id: 'meal',
        name: 'Repas test',
        shortDescription: '',
        description: '',
        categoryId: 'category',
        basePrice: 3000,
        imageAsset: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        modifierGroups: [
          const ModifierGroup(
            id: 'protein',
            title: 'Protéine',
            selection: ModifierSelection.single,
            min: 0,
            max: 1,
            step: 1,
            options: [ModifierOption(id: 'beef', label: 'Bœuf')],
          ),
          _groups[1],
        ],
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (c, _) => TextButton(
              onPressed: () => QuickAddSheet.show(c, product),
              child: const Text('GO'),
            ),
          ),
          GoRoute(
            path: '/food-builder/:id',
            builder: (_, _) => const Text('CFG'),
          ),
        ],
      );
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: catalog,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _tap(t, find.text('GO'));
      expect(find.text('CFG'), findsNothing);
    },
  );
}
