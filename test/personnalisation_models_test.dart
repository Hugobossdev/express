import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/catalog_decoder.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

Map<String, dynamic> _product({bool legacy = false}) => {
  'id': 'p1',
  'name': 'Burger',
  'basePriceMinor': 3000,
  'currency': 'XOF',
  'available': true,
  'prepMinutes': 20,
  'configurable': true,
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
  if (!legacy)
    'removableIngredients': [
      {'id': 'tomate', 'label': 'Tomate'},
    ],
  'modifierGroups': [
    {
      'id': 'g1',
      'title': 'Extras',
      'selection': 'multiple',
      'min': 0,
      'max': 5,
      if (!legacy) 'visibleWhen': ['boeuf'],
      'options': [
        {
          'id': 'fromage',
          'label': 'Fromage',
          'priceDelta': 500,
          'available': true,
          if (!legacy) 'maxQuantity': 3,
        },
      ],
    },
  ],
};

CartItem _item({
  List<SelectedModifier> modifiers = const [],
  List<RemovableIngredient> removals = const [],
}) => CartItem(
  id: 'l1',
  productId: 'p1',
  productName: 'Burger',
  imageAsset: '',
  unitBasePrice: 3000,
  quantity: 1,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  modifiers: modifiers,
  removals: removals,
);

SelectedModifier _fromage(int q) => SelectedModifier(
  groupId: 'g1',
  groupTitle: 'Extras',
  optionId: 'fromage',
  optionLabel: 'Fromage',
  priceDelta: 500,
  quantity: q,
);

void main() {
  test('decodes new catalog fields', () {
    final p = decodeCatalogProduct(_product());
    expect(p.modifierGroups.single.options.single.maxQuantity, 3);
    expect(p.modifierGroups.single.visibleWhen, ['boeuf']);
    expect(p.removableIngredients.single.id, 'tomate');
    expect(p.removableIngredients.single.label, 'Tomate');
  });

  test('legacy catalog decodes with defaults', () {
    final p = decodeCatalogProduct(_product(legacy: true));
    expect(p.modifierGroups.single.options.single.maxQuantity, 1);
    expect(p.modifierGroups.single.visibleWhen, isEmpty);
    expect(p.removableIngredients, isEmpty);
  });

  test('cart line totals use quantity', () {
    final i = _item(modifiers: [_fromage(2)]);
    expect(i.modifiersTotal, 1000);
    expect(i.unitPrice, 4000);
  });

  test('cart json round trip keeps quantity and removals', () {
    final i = CartItem.fromJson(
      _item(
        modifiers: [_fromage(2)],
        removals: const [RemovableIngredient(id: 'tomate', label: 'Tomate')],
      ).toJson(),
    );
    expect(i.modifiers.single.quantity, 2);
    expect(i.removals.single.id, 'tomate');
    final legacy = CartItem.fromJson(
      (_item(modifiers: [_fromage(1)]).toJson()
        ..remove('removals'))
        ..['modifiers'] = [
          {
            'groupId': 'g1',
            'groupTitle': 'E',
            'optionId': 'o',
            'optionLabel': 'O',
            'priceDelta': 100,
          },
        ],
    );
    expect(legacy.modifiers.single.quantity, 1);
    expect(legacy.removals, isEmpty);
  });

  test('request body sends quantity and removal ids', () {
    final body = cartLineRequestJson(
      _item(
        modifiers: [_fromage(2), _fromage(1)],
        removals: const [RemovableIngredient(id: 'tomate', label: 'Tomate')],
      ),
    );
    expect(body['removals'], ['tomate']);
    expect(body['modifiers'], [
      {'groupId': 'g1', 'optionId': 'fromage', 'quantity': 2},
      {'groupId': 'g1', 'optionId': 'fromage'},
    ]);
    expect(cartLineRequestJson(_item()).containsKey('removals'), isFalse);
  });

  test('a dish with only removable ingredients goes to the configurator', () {
    final p = decodeCatalogProduct(
      _product()
        ..['configurable'] = false
        ..['modifierGroups'] = [],
    );
    expect(p.modifierGroups, isEmpty);
    expect(p.configurable, isTrue);
  });

  test('malformed historical modifiers are skipped, not fatal', () {
    final item = OrderItem.fromJson({
      'id': 'l1',
      'productName': 'Burger',
      'imageAsset': '',
      'details': '',
      'unitPrice': 3000,
      'quantity': 1,
      'modifiers': [
        {'optionLabel': 'Sans oignon'},
        _fromage(2).toJson(),
        'x',
      ],
      'removals': [
        {'id': 'tomate'},
        {'id': 'oignon', 'label': 'Oignon'},
      ],
    });
    expect(item.modifiers.single.optionId, 'fromage');
    expect(item.removals.single.id, 'oignon');
  });
}
