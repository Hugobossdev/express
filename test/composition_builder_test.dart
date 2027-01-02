import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/widgets/builder_final_step.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';

ModifierGroup _group(
  String id,
  List<ModifierOption> options, {
  int step = 1,
  int min = 1,
  List<String> visibleWhen = const [],
}) => ModifierGroup(
  id: id,
  title: id,
  selection: ModifierSelection.single,
  min: min,
  max: 1,
  step: step,
  options: options,
  visibleWhen: visibleWhen,
);

const _beef = ModifierOption(id: 'beef', label: 'Bœuf', priceDelta: 500);
const _chicken = ModifierOption(
  id: 'chicken',
  label: 'Poulet',
  isDefault: true,
);
const _peanut = RemovableIngredient(id: 'peanut', label: 'arachide');
const _large = ProductVariant(id: 'large', label: 'Grande', priceDelta: 1000);
const _small = ProductVariant(id: 'small', label: 'Petite', isDefault: true);

Product _meal({
  int price = 3000,
  List<ModifierGroup>? groups,
  List<ProductVariant> variants = const [_small, _large],
  List<RemovableIngredient> removable = const [_peanut],
}) => Product(
  id: 'meal',
  name: 'Garba royal',
  shortDescription: '',
  description: '',
  categoryId: 'category',
  basePrice: price,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  configurable: true,
  modifierGroups:
      groups ??
      [
        _group('protéine', const [_beef, _chicken]),
      ],
  variants: variants,
  removableIngredients: removable,
);

/// Bœuf, grande, sans arachide, 2 portions : 4 500 FCFA l'unité.
CartItem _saved([Product? product]) {
  final p = product ?? _meal();
  final b = FoodBuilderController(p, variantId: 'large')
    ..toggle(p.modifierGroups.first, _beef)
    ..toggleRemoval('peanut')
    ..setQuantity(2)
    ..setInstructions('Bien chaud');
  final item = b.buildCartItem();
  b.dispose();
  return item;
}

Future<void> _recap(WidgetTester tester, FoodBuilderController b) async {
  tester.view.physicalSize = const Size(320, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => b,
      child: MaterialApp(
        theme: lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: const Scaffold(
          body: SingleChildScrollView(child: BuilderFinalStep()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test(
    'rien n’a changé : mêmes choix, au récapitulatif, sans avertissement',
    () {
      final saved = _saved();
      final b = FoodBuilderController(_meal(), savedItem: saved);
      expect(b.original, isNull);
      expect(b.isLastStep, isTrue);
      expect(
        (b.quantity, b.variant?.id, b.instructions),
        (2, 'large', 'Bien chaud'),
      );
      expect([...b.lostRemovals, ...b.droppedChoices], isEmpty);
      expect((b.lostVariant, b.priceChange), (null, null));
      final item = b.buildCartItem();
      expect(item.id, isNot(saved.id));
      expect(item.unitPrice, 4500);
      expect(item.removals.single.id, 'peanut');
    },
  );

  test('option disparue : nommée, groupe vide, aucun défaut remis', () {
    final b = FoodBuilderController(
      _meal(
        groups: [
          _group('protéine', const [_chicken]),
        ],
      ),
      savedItem: _saved(),
    );
    expect(b.droppedChoices, ['Bœuf']);
    expect(b.allSelectedOptionIds, isEmpty);
    expect(b.isComplete, isFalse);
    expect(b.priceChange, isNull);
    b.toggle(b.product.modifierGroups.first, _chicken);
    expect(b.isComplete, isTrue);
  });

  test('groupe obligatoire ajouté depuis : à compléter, jamais prérempli', () {
    final b = FoodBuilderController(
      _meal(
        groups: [
          _group('protéine', const [_beef, _chicken]),
          _group('sauce', const [
            ModifierOption(id: 'tomato', label: 'Tomate', isDefault: true),
          ], step: 2),
        ],
      ),
      savedItem: _saved(),
    );
    expect(b.allSelectedOptionIds, {'beef'});
    expect(b.isComplete, isFalse);
  });

  test('option épuisée : gardée et à corriger', () {
    final b = FoodBuilderController(
      _meal(
        groups: [
          _group('protéine', const [
            ModifierOption(id: 'beef', label: 'Bœuf', available: false),
            _chicken,
          ]),
        ],
      ),
      savedItem: _saved(),
    );
    expect(b.isComplete, isFalse);
    expect(b.missingRequirements.single, contains('retire Bœuf'));
  });

  test(
    'choix d’un groupe désormais masqué : retiré et nommé, sans blocage',
    () {
      final sauce = _group(
        'sauce',
        const [ModifierOption(id: 'tomato', label: 'Tomate')],
        step: 2,
        visibleWhen: const ['beef'],
      );
      final before = _meal(
        groups: [
          _group('protéine', const [_beef, _chicken]),
          sauce,
        ],
      );
      final b0 = FoodBuilderController(before, variantId: 'large')
        ..toggle(before.modifierGroups.first, _beef);
      final saved = b0.buildCartItem();
      expect(saved.modifiers, hasLength(2));
      final b = FoodBuilderController(
        _meal(
          groups: [
            _group('protéine', const [_chicken]),
            sauce,
          ],
        ),
        savedItem: saved,
      );
      expect(b.droppedChoices, ['Bœuf', 'Tomate']);
      b.toggle(b.product.modifierGroups.first, _chicken);
      expect(b.isComplete, isTrue);
    },
  );

  test('variante disparue ou sans équivalent : nommée et à choisir', () {
    final gone = FoodBuilderController(
      _meal(variants: const [_small]),
      savedItem: _saved(),
    );
    final untranslated = FoodBuilderController(
      _meal(variants: const [_small]),
      savedItem: CartItem.fromJson({..._saved().toJson(), 'variantId': null}),
    );
    for (final b in [gone, untranslated]) {
      expect(b.lostVariant, 'Grande');
      expect(b.variant, isNull);
      expect(b.isComplete, isFalse);
      b.setVariant(_small);
      expect(b.isComplete, isTrue);
    }
  });

  test(
    'retrait disparu : ajout bloqué jusqu’à « J’ai compris », panier compris',
    () {
      final product = _meal(removable: const []);
      for (final b in [
        FoodBuilderController(product, savedItem: _saved()),
        FoodBuilderController(product, initialItem: _saved()),
      ]) {
        expect(b.lostRemovals, ['arachide']);
        expect(b.needsRemovalConfirmation, isTrue);
        expect(b.isComplete, isFalse);
        expect(b.buildCartItem, throwsStateError);
        b.confirmLostRemovals();
        expect(b.isComplete, isTrue);
        expect(b.buildCartItem().removals, isEmpty);
      }
    },
  );

  test('plus aucune variante : celle d’avant est nommée', () {
    for (final variantId in ['large', null]) {
      final b = FoodBuilderController(
        _meal(variants: const []),
        savedItem: CartItem.fromJson({
          ..._saved().toJson(),
          'variantId': variantId,
        }),
      );
      expect(b.lostVariant, 'Grande');
      expect(b.isComplete, isTrue);
    }
  });

  test('niveau de piment repris par un groupe du plat : nommé', () {
    FoodBuilderController reopen(String level, {required int min}) {
      final before = FoodBuilderController(_meal(), variantId: 'large')
        ..setSpiceLevel(level);
      return FoodBuilderController(
        _meal(
          groups: [
            _group('protéine', const [_beef, _chicken]),
            _group(
              'piment',
              const [ModifierOption(id: 'fort', label: 'Fort')],
              step: 2,
              min: min,
            ),
          ],
        ),
        savedItem: before.buildCartItem(),
      );
    }

    expect(reopen('Doux', min: 0).droppedChoices, ['Piment : Doux']);
    // Un groupe obligatoire fait déjà rechoisir.
    expect(reopen('Sans piment', min: 1).droppedChoices, [
      'Piment : Sans piment',
    ]);
    final silent = reopen('Sans piment', min: 0);
    expect(silent.lostRemovals, ['piment']);
    expect(silent.isComplete, isFalse);
    expect(reopen('Normal', min: 0).droppedChoices, isEmpty);
  });

  test('article du panier : les défauts sont toujours remis', () {
    final b = FoodBuilderController(
      _meal(
        groups: [
          _group('protéine', const [_chicken]),
        ],
      ),
      initialItem: _saved(),
    );
    expect(b.allSelectedOptionIds, {'chicken'});
    expect(b.stepIndex, 0);
    expect(b.isComplete, isTrue);
  });

  testWidgets('le récapitulatif nomme tout ce qui a changé', (tester) async {
    final b = FoodBuilderController(
      _meal(
        groups: [
          _group('protéine', const [_chicken]),
        ],
        variants: const [_small],
        removable: const [],
      ),
      savedItem: _saved(),
    );
    await _recap(tester, b);
    expect(find.textContaining('Bœuf'), findsOneWidget);
    expect(find.textContaining('Grande'), findsOneWidget);
    expect(find.textContaining('« Sans arachide »'), findsOneWidget);
    expect(find.text('À compléter'), findsWidgets);
    await tester.tap(find.text('J’ai compris'));
    await tester.pumpAndSettle();
    expect(b.needsRemovalConfirmation, isFalse);
    expect(find.text('J’ai compris'), findsNothing);
    expect(find.textContaining('« Sans arachide »'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('le prix enregistré et le prix du jour sont dits', (
    tester,
  ) async {
    final b = FoodBuilderController(_meal(price: 3300), savedItem: _saved());
    await _recap(tester, b);
    expect(
      find.textContaining(
        RegExp('Enregistrée à 4.500.FCFA, aujourd’hui 4.800.FCFA'),
      ),
      findsOneWidget,
    );
    expect(b.buildCartItem().unitPrice, 4800);
  });
}
