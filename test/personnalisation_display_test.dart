import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';

SelectedModifier _mod(String label, int q) => SelectedModifier(
  groupId: 'g',
  groupTitle: 'G',
  optionId: label,
  optionLabel: label,
  priceDelta: 500,
  quantity: q,
);

CartItem _item({
  List<SelectedModifier> modifiers = const [],
  List<RemovableIngredient> removals = const [],
}) => CartItem(
  id: 'c1',
  productId: 'p1',
  productName: 'Pizza',
  imageAsset: '',
  unitBasePrice: 3000,
  quantity: 1,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  modifiers: modifiers,
  removals: removals,
);

void main() {
  test('modifierLabel: quantité > 1 préfixée, sinon libellé seul', () {
    expect(modifierLabel(_mod('Fromage', 2)), '2× Fromage');
    expect(modifierLabel(_mod('Fromage', 1)), 'Fromage');
  });

  test('ligne panier : 2× Fromage et Sans Tomate', () {
    final line = _item(
      modifiers: [_mod('Fromage', 2)],
      removals: const [RemovableIngredient(id: 'r', label: 'Tomate')],
    ).summaryLine;
    expect(line, contains('2× Fromage'));
    expect(line, contains('Sans Tomate'));
  });

  test('ligne sans personnalisation inchangée', () {
    expect(_item().summaryLine, 'Recette classique');
    expect(_item(modifiers: [_mod('Fromage', 1)]).summaryLine, 'Fromage');
  });

  test('legacy snapshot : ni 1× ni Sans', () {
    final o = OrderItem.fromJson({
      'id': 'o1',
      'productName': 'Pizza',
      'imageAsset': '',
      'details': 'Fromage',
      'unitPrice': 3500,
      'quantity': 1,
      'modifiers': [
        {
          'groupId': 'g',
          'groupTitle': 'G',
          'optionId': 'f',
          'optionLabel': 'Fromage',
          'priceDelta': 500,
        },
      ],
    });
    expect(o.modifiers.single.quantity, 1);
    expect(o.removals, isEmpty);
    expect(o.details, 'Fromage');
    expect(o.details, isNot(contains('1×')));
    expect(o.details, isNot(contains('Sans')));
  });

  test('snapshot récent : quantity et removals décodés', () {
    final o = OrderItem.fromJson({
      'id': 'o1',
      'productName': 'Pizza',
      'imageAsset': '',
      'details': '2× Fromage • Sans Tomate',
      'unitPrice': 4000,
      'quantity': 1,
      'modifiers': [
        {
          'groupId': 'g',
          'groupTitle': 'G',
          'optionId': 'f',
          'optionLabel': 'Fromage',
          'priceDelta': 500,
          'quantity': 2,
        },
      ],
      'removals': [
        {'id': 'r', 'label': 'Tomate'},
      ],
    });
    expect(o.modifiers.single.quantity, 2);
    expect(o.removals.single.label, 'Tomate');
  });
}
