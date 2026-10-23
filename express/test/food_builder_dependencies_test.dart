import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

Product configured({bool available = true}) => Product.fromJson({
  ...DemoCatalog.products().first.toJson(),
  'modifierGroups': [
    {
      'id': 'sauce',
      'title': 'Sauce',
      'selection': 'multiple',
      'min': 0,
      'max': 1,
      'step': 1,
      'options': [
        const ModifierOption(
          id: 'extra',
          label: 'Supplément',
          priceDelta: 100,
          requiresOptionIds: ['base'],
        ).toJson(),
      ],
    },
    {
      'id': 'bases',
      'title': 'Bases',
      'selection': 'multiple',
      'min': 0,
      'max': 1,
      'step': 2,
      'options': [
        ModifierOption(id: 'base', label: 'Riz', available: available).toJson(),
      ],
    },
  ],
});
void main() {
  test('dependency field roundtrips and remains optional for old catalogs', () {
    final p = configured();
    expect(
      Product.fromJson(p.toJson())
          .modifierGroups
          .first
          .options
          .first
          .requiresOptionIds,
      ['base'],
    );
    expect(
      const ModifierOption(id: 'old', label: 'Old').requiresOptionIds,
      isEmpty,
    );
  });
  test('later-step dependency is explicit, not auto-added, and blocks final submission', () {
    final b = FoodBuilderController(configured());
    final dependent = b.product.modifierGroups.first;
    final required = b.product.modifierGroups.last;
    b.toggle(dependent, dependent.options.single);
    expect(b.canContinue, true);
    expect(b.isComplete, false);
    expect(b.selectedIn('bases'), isEmpty);
    expect(b.dependencyErrors.single, contains('Riz'));
    b.next();
    b.toggle(required, required.options.single);
    expect(b.isComplete, true);
    expect(b.buildCartItem().modifiers.length, 2);
    b.toggle(required, required.options.single);
    expect(b.isComplete, false);
    expect(b.selectedIn('sauce'), {'extra'});
    b.toggle(dependent, dependent.options.single);
    expect(b.isComplete, true);
  });
  test('unavailable prerequisite cannot satisfy dependency', () {
    final b = FoodBuilderController(configured(available: false));
    final g = b.product.modifierGroups.first;
    b.toggle(g, g.options.single);
    final required = b.product.modifierGroups.last;
    b.toggle(required, required.options.single);
    expect(b.isComplete, false);
    expect(b.missingRequirements.join(), contains('Riz'));
  });
}
