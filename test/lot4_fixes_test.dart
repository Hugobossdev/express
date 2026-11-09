import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';

import 'fixtures/mock_repositories.dart';

Product _dish(String id) => Product(
  id: id,
  name: 'Placali',
  kitchenId: 'k1',
  shortDescription: '',
  description: '',
  categoryId: 'c',
  basePrice: 3500,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _Favorites implements FavoritesRepository {
  _Favorites(this.ids);
  final List<String> ids;
  @override
  Future<List<String>> fetch() async => ids;
  @override
  Future<void> add(String productId) async {}
  @override
  Future<void> remove(String productId) async {}
}

void main() {
  test(
    'a re-quote that only rewrites timestamps does not block an edit',
    () async {
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      await cart.init();
      cart.setDeliveryContext('k1', available: true, zoneId: 'z1');
      await cart.addItem(
        CartItem.fromBuilder(
          id: 'line-1',
          product: _dish('p1'),
          variant: null,
          modifiers: const [],
          quantity: 1,
        ),
      );
      // The builder opened on this line before a quote rewrote its timestamps.
      final opened = CartItem.fromJson({
        ...cart.items.single.toJson(),
        'createdAt': '2020-01-01T00:00:00.000Z',
        'updatedAt': '2020-01-01T00:00:00.000Z',
      });

      await cart.replaceItem(opened, opened.copyWith(quantity: 3));
      expect(cart.items.single.quantity, 3);
      cart.dispose();
    },
  );

  test('favorites missing from the zone menu are counted, not lost', () async {
    final catalog = CatalogController(
      MockCatalogRepository(),
      favorites: _Favorites(['p1', 'other-kitchen-dish']),
    )..products = [_dish('p1')];
    await catalog.refreshFavorites();

    expect(catalog.favoriteProducts.map((p) => p.id), ['p1']);
    expect(catalog.unavailableFavoritesCount, 1);
    catalog.dispose();
  });
}
