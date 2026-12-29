import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';

import 'fixtures/mock_repositories.dart';

Product dish(String id, String name, String kitchen, {String? offer}) =>
    Product(
      id: id,
      offerId: offer,
      name: name,
      kitchenId: kitchen,
      shortDescription: '',
      description: '',
      categoryId: 'c',
      basePrice: 3500,
      imageAsset: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );

CartItem lineFor(Product p, {int quantity = 2, String? note}) =>
    CartItem.fromBuilder(
      id: 'line-1',
      product: p,
      variant: null,
      modifiers: const [],
      quantity: quantity,
      note: note,
    );

void main() {
  group('cart revalidation after a zone change', () {
    test(
      'plain dishes are replaced by the same dish of the new kitchen',
      () async {
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        await cart.init();
        cart.setDeliveryContext('kitchen-a', available: true, zoneId: 'za');
        final old = dish('a1', 'Placali', 'kitchen-a', offer: 'o1');
        await cart.addItem(lineFor(old, quantity: 2, note: 'sans piment'));

        cart.setDeliveryContext('kitchen-b', available: true, zoneId: 'zb');
        expect(cart.hasIncompatibleItems, isTrue);

        final left = await cart.revalidateContext(
          // Un homonyme sans lien n’est pas le même plat ; le nom du plat lié peut changer.
          catalog: [
            dish('b0', 'Placali', 'kitchen-b'),
            dish('b1', 'Placali royal', 'kitchen-b', offer: 'o1'),
          ],
        );

        expect(left, 0);
        expect(cart.hasIncompatibleItems, isFalse);
        expect(cart.items.single.productId, 'b1');
        expect(cart.items.single.quantity, 2);
        expect(cart.items.single.note, 'sans piment');
        cart.dispose();
      },
    );

    test(
      'dishes missing from the new kitchen stay flagged and are counted',
      () async {
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        await cart.init();
        cart.setDeliveryContext('kitchen-a', available: true, zoneId: 'za');
        await cart.addItem(lineFor(dish('a1', 'Placali', 'kitchen-a')));
        cart.setDeliveryContext('kitchen-b', available: true, zoneId: 'zb');

        // Même nom, mais aucun lien : un autre plat.
        final left = await cart.revalidateContext(
          catalog: [dish('b2', 'Placali', 'kitchen-b')],
        );

        expect(left, 1);
        expect(cart.items.single.productId, 'a1');
        expect(cart.hasIncompatibleItems, isTrue);
        cart.dispose();
      },
    );
  });

  test('a line with removals is never swapped for a plain twin', () async {
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    await cart.init();
    cart.setDeliveryContext('kitchen-a', available: true, zoneId: 'za');
    await cart.addItem(
      CartItem.fromBuilder(
        id: 'line-1',
        product: dish('a1', 'Placali', 'kitchen-a', offer: 'o1'),
        variant: null,
        modifiers: const [],
        quantity: 1,
        removals: const [RemovableIngredient(id: 'tomate', label: 'Tomate')],
      ),
    );
    cart.setDeliveryContext('kitchen-b', available: true, zoneId: 'zb');

    final left = await cart.revalidateContext(
      catalog: [dish('b1', 'Placali', 'kitchen-b', offer: 'o1')],
    );

    expect(left, 1);
    expect(cart.items.single.productId, 'a1');
    expect(cart.items.single.removals.single.id, 'tomate');
    cart.dispose();
  });

  test('changing zone selects a saved address of the new zone', () async {
    final session = SessionController(
      auth: HttpAuthRepository(
        HttpApiClient(baseUrl: 'https://fixture.test/api/v1'),
      ),
      delivery: MockDeliveryRepository(),
    );
    final now = DateTime(2026);
    DeliveryZone zone(String id) => DeliveryZone(
      id: id,
      name: id,
      city: 'Abidjan',
      served: true,
      deliveryFee: 500,
      etaMinutes: 25,
    );
    Address address(String id, String zoneId, {bool isDefault = false}) =>
        Address(
          id: id,
          userId: 'u',
          label: id,
          line1: 'test',
          district: 'd',
          city: 'Abidjan',
          zoneId: zoneId,
          isDefault: isDefault,
          createdAt: now,
          updatedAt: now,
        );
    session.addresses = [
      address('in-a', 'za'),
      address('in-b', 'zb', isDefault: true),
    ];
    session.selectAddress(session.addresses.first);
    expect(session.selectedAddress?.id, 'in-a');

    session.setZone(zone('zb'));
    expect(session.selectedAddress?.id, 'in-b');

    session.setZone(zone('zc'));
    expect(session.selectedAddress, isNull);
    session.dispose();
  });
}
