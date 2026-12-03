import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/builder/widgets/builder_options.dart';
import 'package:miadounou/theme.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'fixtures/mock_repositories.dart';

const _groups = [
  ModifierGroup(
    id: 'base',
    title: 'Ta base',
    // Repeats the rule line: must not be shown twice.
    subtitle: 'Obligatoire · 1 choix',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    options: [
      ModifierOption(id: 'riz', label: 'Riz', imageAsset: 'assets/none.png'),
      ModifierOption(
        id: 'attieke',
        label: 'Attiéké',
        priceDelta: 300,
        imageAsset: 'assets/none.png',
      ),
      ModifierOption(
        id: 'igname',
        label: 'Igname',
        available: false,
        imageAsset: 'assets/none.png',
      ),
    ],
  ),
  ModifierGroup(
    id: 'sauces',
    title: 'Tes sauces',
    selection: ModifierSelection.multiple,
    min: 2,
    max: 2,
    step: 2,
    options: [
      ModifierOption(id: 'tomate', label: 'Tomate'),
      ModifierOption(id: 'piment', label: 'Pimentée', priceDelta: 200),
      ModifierOption(
        id: 'arachide',
        label: 'Arachide',
        allergens: ['Arachide'],
        incompatibleWith: ['tomate'],
      ),
    ],
  ),
];

Product _meal() => Product(
  id: 'meal',
  name: 'Bol garba',
  shortDescription: 'Le bol du jour',
  description: '',
  categoryId: 'category',
  basePrice: 2500,
  prepMinutes: 15,
  imageAsset: 'assets/none.png',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  configurable: true,
  modifierGroups: _groups,
);

Future<CartController> _pump(
  WidgetTester t, {
  Size size = const Size(400, 900),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final catalog = CatalogController(MockCatalogRepository())
    ..products = [_meal()]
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
        builder: (_, _) => const FoodBuilderPage(productId: 'meal'),
      ),
      GoRoute(path: '/panier', builder: (_, _) => const Text('PANIER')),
    ],
  );
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: session),
      ],
      child: MaterialApp.router(theme: lightTheme, routerConfig: router),
    ),
  );
  await t.pumpAndSettle();
  return cart;
}

FoodBuilderController _b(WidgetTester t) => Provider.of<FoodBuilderController>(
  t.element(find.text('Compose ton plat')),
  listen: false,
);

Future<void> _tap(WidgetTester t, Finder finder) async {
  // The step list is lazy: rows far below are only built once scrolled to.
  if (finder.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(finder.first);
  await t.pumpAndSettle();
  await t.tap(finder.first);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a subtitle that repeats the rule line is not shown', (t) async {
    await _pump(t);
    expect(find.text('Obligatoire · 1 choix'), findsNothing);
    expect(find.text('Obligatoire'), findsWidgets);
    expect(find.text('1 choix'), findsOneWidget);
  });

  testWidgets('photo options become cards, with price and unavailability', (
    t,
  ) async {
    await _pump(t);
    expect(find.byType(OptionCard), findsNWidgets(3));
    expect(find.text('Bol garba'), findsOneWidget); // hero
    expect(find.text('Dès 2 500 FCFA'), findsOneWidget);
    expect(find.text('+ 300 FCFA'), findsOneWidget);
    expect(find.text('Indisponible'), findsOneWidget);
    await _tap(t, find.text('Attiéké'));
    expect(_b(t).isSelected('base', 'attieke'), isTrue);
    // The exhausted option cannot be picked.
    await _tap(t, find.text('Igname'));
    expect(_b(t).isSelected('base', 'igname'), isFalse);
    expect(find.text('2 800 FCFA'), findsOneWidget);
  });

  testWidgets('sauces are chips; rule, limit and conflict are spelled out', (
    t,
  ) async {
    await _pump(t);
    await _tap(t, find.text('Continuer'));
    expect(find.byType(OptionChip), findsNWidgets(3));
    expect(find.text('2 choix'), findsOneWidget);
    expect(find.text('Encore 2'), findsOneWidget);
    // Incomplete step: the action says so and guides instead of advancing.
    expect(find.text('Complète cette étape'), findsOneWidget);
    expect(find.textContaining('Tes sauces : 2 choix requis'), findsOneWidget);
    await _tap(t, find.text('Complète cette étape'));
    expect(_b(t).stepIndex, 1);
    await _tap(t, find.text('Tomate'));
    expect(find.text('Encore 1'), findsOneWidget);
    expect(
      find.text('Arachide : Incompatible avec « Tomate »'),
      findsOneWidget,
    );
    await _tap(t, find.text('Arachide'));
    expect(_b(t).isSelected('sauces', 'arachide'), isFalse);
    await _tap(t, find.text('Pimentée'));
    expect(find.text('Maximum atteint'), findsOneWidget);
    expect(find.text('Continuer'), findsOneWidget);
  });

  testWidgets('composition sheet, review links and progress keep choices', (
    t,
  ) async {
    final cart = await _pump(t);
    await _tap(t, find.text('Attiéké'));
    await _tap(t, find.text('Continuer'));
    await _tap(t, find.text('Tomate'));
    await _tap(t, find.text('Pimentée'));
    // The strip opens the full composition without leaving the step.
    await _tap(t, find.bySemanticsLabel('Voir ma composition'));
    expect(find.text('Ta composition'), findsOneWidget);
    await t.tapAt(const Offset(200, 20));
    await t.pumpAndSettle();
    expect(find.text('Ta composition'), findsNothing);
    expect(_b(t).stepIndex, 1);

    await _tap(t, find.text('Continuer'));
    expect(find.text('Vérifie ta composition'), findsOneWidget);
    expect(find.text('Suppléments'), findsOneWidget);
    expect(find.text('+ 500 FCFA'), findsOneWidget);
    // « Modifier » goes back to that group's step, nothing lost.
    await _tap(t, find.bySemanticsLabel('Modifier Ta base'));
    expect(_b(t).stepIndex, 0);
    expect(_b(t).isSelected('base', 'attieke'), isTrue);
    expect(_b(t).isSelected('sauces', 'piment'), isTrue);

    // A done segment of the progress is a link back as well.
    await _tap(t, find.text('Continuer'));
    await _tap(t, find.text('Continuer'));
    await _tap(t, find.bySemanticsLabel('Revenir à l’étape Tes sauces'));
    expect(_b(t).stepIndex, 1);
    await _tap(t, find.text('Continuer'));

    await _tap(t, find.text('Épicé'));
    expect(find.textContaining('Piment : Épicé'), findsOneWidget);
    await _tap(t, find.text('Ajouter au panier'));
    final item = cart.items.single;
    expect(item.unitPrice, 3000);
    expect(item.preferences?.spiceLevel, 'Épicé');
    expect(
      item.modifiers.map((m) => m.optionId),
      containsAll(['attieke', 'tomate', 'piment']),
    );
  });

  testWidgets('declared allergens are shown without promising more', (t) async {
    await _pump(t);
    await _tap(t, find.text('Continuer'));
    await _tap(t, find.text('Arachide'));
    await _tap(t, find.text('Pimentée'));
    await _tap(t, find.text('Continuer'));
    expect(find.text('Allergènes de ta composition'), findsOneWidget);
    expect(find.textContaining('traces d’autres allergènes'), findsOneWidget);
  });

  for (final scale in [1.0, 1.4]) {
    testWidgets('every step fits a 360×640 phone at text scale $scale', (
      t,
    ) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(t, size: const Size(360, 640));
      expect(t.takeException(), isNull);
      await _tap(t, find.text('Continuer'));
      await _tap(t, find.text('Tomate'));
      await _tap(t, find.text('Pimentée'));
      expect(t.takeException(), isNull);
      await _tap(t, find.text('Continuer'));
      expect(t.takeException(), isNull);
      expect(find.text('Ajouter au panier'), findsOneWidget);
    });

    testWidgets('every step and the composition sheet meet tap target and '
        'label guidelines at text scale $scale', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final semantics = t.ensureSemantics();
      try {
        // [where] names the step in the failure message.
        Future<void> check(String where) async {
          for (final g in [
            androidTapTargetGuideline,
            labeledTapTargetGuideline,
          ]) {
            await expectLater(t, meetsGuideline(g), reason: where);
          }
        }

        await _pump(t);
        await check('base');
        await _tap(t, find.text('Attiéké'));
        await _tap(t, find.text('Continuer'));
        await _tap(t, find.text('Tomate'));
        await _tap(t, find.text('Pimentée'));
        await check('sauces');
        await _tap(t, find.bySemanticsLabel('Voir ma composition'));
        await check('composition');
        await t.tapAt(const Offset(200, 20));
        await t.pumpAndSettle();
        await _tap(t, find.text('Continuer'));
        await check('review');
      } finally {
        semantics.dispose();
      }
    });
  }
}
