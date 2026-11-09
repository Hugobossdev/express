import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

const _groups = [
  ModifierGroup(
    id: 'protein',
    title: 'Protéine',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    options: [
      ModifierOption(id: 'beef', label: 'Bœuf', incompatibleWith: ['milk']),
      ModifierOption(id: 'chicken', label: 'Poulet', isDefault: true),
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

Product _meal({List<ModifierGroup> groups = _groups}) => Product(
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
  modifierGroups: groups,
  variants: const [
    ProductVariant(id: 'small', label: 'Petite'),
    ProductVariant(id: 'large', label: 'Grande', isDefault: true),
  ],
);

void main() {
  test('blocked reason names the conflicting option', () {
    final choices = ModifierChoices(
      _groups,
      initial: {
        'protein': {'beef'},
      },
    );
    expect(
      choices.blockedReason(_groups[1], _groups[1].options[0]),
      'Incompatible avec « Bœuf »',
    );
  });

  test(
    'cart edit drops choices removed from the catalog and restores defaults',
    () {
      final saved = FoodBuilderController(_meal()).buildCartItem();
      final stale = CartItem.fromJson({
        ...saved.toJson(),
        'modifiers': [
          {
            'groupId': 'protein',
            'groupTitle': 'Protéine',
            'optionId': 'lamb',
            'optionLabel': 'Agneau',
            'priceDelta': 500,
          },
          {
            'groupId': 'side',
            'groupTitle': 'Accompagnement',
            'optionId': 'fries',
            'optionLabel': 'Frites',
            'priceDelta': 0,
          },
          {
            'groupId': 'sauce',
            'groupTitle': 'Sauce',
            'optionId': 'tomato',
            'optionLabel': 'Tomate',
            'priceDelta': 0,
          },
        ],
      });
      final edit = FoodBuilderController(_meal(), initialItem: stale);
      expect(edit.droppedChoices, ['Agneau', 'Frites']);
      expect(edit.allSelectedOptionIds, {'chicken', 'tomato'});
      expect(edit.isComplete, isTrue);
      expect(edit.buildCartItem().unitPrice, 3000);
      edit.dispose();
    },
  );

  test('a stale variant link falls back to the default variant', () {
    final b = FoodBuilderController(_meal(), variantId: 'gone');
    expect(b.variant?.id, 'large');
    b.dispose();
  });
}
