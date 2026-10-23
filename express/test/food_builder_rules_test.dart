import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

ModifierGroup group(
  String id,
  List<ModifierOption> options, {
  ModifierSelection selection = ModifierSelection.single,
  int min = 1,
  int max = 1,
}) => ModifierGroup(
  id: id,
  title: id,
  selection: selection,
  min: min,
  max: max,
  options: options,
  step: 1,
);
Product product(List<ModifierGroup> groups) => Product.fromJson({
  ...DemoCatalog.products().first.toJson(),
  'basePrice': 1000,
  'allergens': ['lait'],
  'modifierGroups': groups.map((g) => g.toJson()).toList(),
});
void main() {
  for (final reverse in [false, true]) {
    test(
      'defaults avoid ${reverse ? 'reverse' : 'direct'} incompatibility and choose alternative',
      () {
        final a = group('base', [
          ModifierOption(
            id: 'rice',
            label: 'Riz',
            incompatibleWith: reverse ? ['fish'] : [],
          ),
        ]);
        final b = group('protein', [
          ModifierOption(
            id: 'fish',
            label: 'Poisson',
            incompatibleWith: reverse ? [] : ['rice'],
          ),
          const ModifierOption(id: 'chicken', label: 'Poulet'),
        ]);
        final c = FoodBuilderController(product([a, b]));
        expect(c.selectedIn('base'), {'rice'});
        expect(c.selectedIn('protein'), {'chicken'});
        expect(c.isComplete, true);
      },
    );
  }
  test(
    'unsatisfiable defaults remain incomplete instead of silently conflicting',
    () {
      final c = FoodBuilderController(
        product([
          group('a', [const ModifierOption(id: 'one', label: 'One')]),
          group('b', [
            const ModifierOption(
              id: 'two',
              label: 'Two',
              incompatibleWith: ['one'],
            ),
          ]),
        ]),
      );
      expect(c.selectedIn('b'), isEmpty);
      expect(c.isComplete, false);
      expect(c.missingRequirements, contains('b : 1 choix requis'));
    },
  );
  test(
    'radio replacement ignores old option but preserves cross-group conflicts',
    () {
      final c = FoodBuilderController(
        product([
          group('base', [
            const ModifierOption(
              id: 'rice',
              label: 'Riz',
              incompatibleWith: ['pasta'],
            ),
            const ModifierOption(
              id: 'pasta',
              label: 'Pâtes',
              incompatibleWith: ['rice'],
            ),
            const ModifierOption(
              id: 'bread',
              label: 'Pain',
              incompatibleWith: ['sauce'],
            ),
          ]),
          group('sauces', [const ModifierOption(id: 'sauce', label: 'Sauce')]),
        ]),
      );
      final g = c.product.modifierGroups.first;
      expect(c.isBlocked(g, g.options[1]), false);
      c.toggle(g, g.options[1]);
      expect(c.selectedIn(g.id), {'pasta'});
      expect(c.isBlocked(g, g.options[2]), true);
      c.toggle(g, g.options[2]);
      expect(c.selectedIn(g.id), {'pasta'});
      expect(c.selectedIn('sauces'), {'sauce'});
      expect(c.isComplete, true);
    },
  );
  test('multiple limits, unavailable choices and deselection are enforced', () {
    final c = FoodBuilderController(
      product([
        group(
          'extras',
          [
            const ModifierOption(id: 'one', label: 'One'),
            const ModifierOption(id: 'two', label: 'Two'),
            const ModifierOption(id: 'off', label: 'Off', available: false),
          ],
          selection: ModifierSelection.multiple,
          min: 1,
          max: 1,
        ),
      ]),
    );
    final g = c.product.modifierGroups.single;
    c.toggle(g, g.options[2]);
    expect(c.isComplete, false);
    c.toggle(g, g.options[0]);
    c.toggle(g, g.options[1]);
    expect(c.selectedIn(g.id), {'one'});
    c.toggle(g, g.options[0]);
    expect(c.selectedIn(g.id), isEmpty);
    expect(c.isComplete, false);
    c.toggle(g, g.options[1]);
    expect(c.isComplete, true);
    expect(() => c.selectedIn(g.id).add('forged'), throwsUnsupportedError);
  });
  test('optional radio deselects and zero-max groups stay empty', () {
    final c = FoodBuilderController(
      product([
        group('optional', [
          const ModifierOption(id: 'one', label: 'One'),
        ], min: 0),
        group(
          'zero',
          [const ModifierOption(id: 'two', label: 'Two')],
          min: 0,
          max: 0,
        ),
      ]),
    );
    final g = c.product.modifierGroups.first;
    c.toggle(g, g.options.single);
    c.toggle(g, g.options.single);
    expect(c.selectedIn(g.id), isEmpty);
    final zero = c.product.modifierGroups.last;
    c.toggle(zero, zero.options.single);
    expect(c.selectedIn(zero.id), isEmpty);
    expect(c.isComplete, true);
  });
  test(
    'replacement updates integer price, allergen union and cart snapshot',
    () {
      final c = FoodBuilderController(
        product([
          group('extras', [
            const ModifierOption(
              id: 'nuts',
              label: 'Noix',
              priceDelta: 200,
              allergens: ['noix', 'lait'],
            ),
            const ModifierOption(
              id: 'egg',
              label: 'Œuf',
              priceDelta: 100,
              allergens: ['œuf'],
            ),
          ]),
        ]),
      );
      c.setQuantity(3);
      expect(c.totalPrice, 3600);
      expect(c.allergens.toSet(), {'lait', 'noix'});
      final g = c.product.modifierGroups.single;
      c.toggle(g, g.options.last);
      final item = c.buildCartItem();
      expect(c.totalPrice, 3300);
      expect(item.allergens.toSet(), {'lait', 'œuf'});
      expect(item.modifiers.single.optionId, 'egg');
      expect(item.quantity, 3);
      c.setQuantity(999);
      expect(c.quantity, 20);
      c.setQuantity(0);
      expect(c.quantity, 1);
    },
  );
  test(
    'foreign option and unavailable product cannot produce a valid submission',
    () {
      final c = FoodBuilderController(
        product([
          group('extras', [
            const ModifierOption(id: 'one', label: 'One'),
          ], min: 0),
        ]),
      );
      final g = c.product.modifierGroups.single;
      c.toggle(g, const ModifierOption(id: 'forged', label: 'Forged'));
      expect(c.selectedIn(g.id), isEmpty);
      final unavailable = FoodBuilderController(
        c.product.copyWith(available: false),
      );
      expect(unavailable.isComplete, false);
    },
  );
}
