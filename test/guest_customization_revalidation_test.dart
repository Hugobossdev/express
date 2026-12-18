import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';

import 'fixtures/mock_repositories.dart';

/// Le serveur refuse (ou non) la composition selon `outcome`.
class _Pricing extends MockPricingRepository {
  _Pricing(this.outcome);
  final Object? outcome;
  @override
  Future<void> validateCustomization(CartItem item) async {
    if (outcome != null && item.id == 'perso') throw outcome!;
  }
}

Product _dish() => Product(
  id: 'p1',
  name: 'Bowl',
  kitchenId: 'k',
  shortDescription: '',
  description: '',
  categoryId: 'c',
  basePrice: 3500,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

CartItem _line(String id, {bool custom = true}) => CartItem.fromBuilder(
  id: id,
  product: _dish(),
  variant: null,
  modifiers: custom
      ? const [
          SelectedModifier(
            groupId: 'g',
            groupTitle: 'Base',
            optionId: 'o',
            optionLabel: 'Riz',
            priceDelta: 0,
            quantity: 1,
          ),
        ]
      : const [],
  quantity: 1,
);

Future<CartController> _init(Object? outcome) async {
  final cart = CartController(
    cart: MockCartRepository(),
    pricing: _Pricing(outcome),
  );
  await cart.init(guestItems: [_line('perso'), _line('simple', custom: false)]);
  return cart;
}

void main() {
  test('composition invalide : non fusionnée, message du serveur', () async {
    final cart = await _init(
      const ApiException('Option indisponible : Riz', statusCode: 400),
    );
    expect(cart.items.map((i) => i.id), ['simple']);
    expect(cart.guestRejectedNotice, contains('Option indisponible'));
    expect(cart.guestRejectedNotice, startsWith('Une composition de ton panier'));
    cart.dispose();
  });

  test('composition valide : fusionnée, pas de message', () async {
    final cart = await _init(null);
    expect(cart.items.map((i) => i.id), ['perso', 'simple']);
    expect(cart.guestRejectedNotice, isNull);
    cart.dispose();
  });

  test('erreur réseau : aucune ligne perdue', () async {
    final cart = await _init(const ApiException('Réseau coupé'));
    expect(cart.items.map((i) => i.id), ['perso', 'simple']);
    expect(cart.guestRejectedNotice, isNull);
    cart.dispose();
  });
}
