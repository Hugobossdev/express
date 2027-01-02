import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/main.dart';
import 'package:miadounou/nav.dart';
import 'package:provider/provider.dart';

import 'fixtures/mock_repositories.dart';

CartItem _line(String id) => CartItem(
  id: id,
  productId: 'p-$id',
  productName: 'Riz',
  imageAsset: '',
  unitBasePrice: 1500,
  quantity: 1,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

DeliveryZone _zone(String id) => DeliveryZone(
  id: id,
  name: id,
  city: 'Abidjan',
  served: true,
  deliveryFee: 500,
  etaMinutes: 25,
  kitchenId: 'k',
);

Address _address(String id, String zoneId) => Address(
  id: id,
  userId: 'u',
  label: id,
  line1: 'test',
  district: 'd',
  city: 'Abidjan',
  zoneId: zoneId,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

/// Records what each server quote was asked for.
class _Pricing extends MockPricingRepository {
  final asked = <String>[];
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) async {
    asked.add('${zone?.id}/$addressId');
    return const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
  }
}

class _Delivery extends MockDeliveryRepository {
  List<Address> saved = [_address('a1', 'za'), _address('a2', 'zb')];
  bool offline = false;
  @override
  Future<List<DeliveryZone>> fetchZones() async =>
      offline ? throw Exception('offline') : [_zone('za'), _zone('zb')];
  @override
  Future<List<Address>> fetchAddresses() async => List.of(saved);
  @override
  Future<void> deleteAddress(String id) async =>
      saved = saved.where((a) => a.id != id).toList();
}

class _FailingFavorites implements FavoritesRepository {
  @override
  Future<List<String>> fetch() async => const [];
  @override
  Future<void> add(String productId) async => throw Exception('refus');
  @override
  Future<void> remove(String productId) async => throw Exception('refus');
}

void main() {
  test(
    'un ajout avant la fin du chargement garde le panier du compte',
    () async {
      final repo = MockCartRepository();
      await repo.save([_line('compte')]);
      final cart = CartController(cart: repo, pricing: _Pricing());
      addTearDown(cart.dispose);
      await cart.addItem(_line('nouveau'));
      expect(cart.items.map((i) => i.id), ['compte', 'nouveau']);
    },
  );

  test('adresse et zone choisies ensemble : un seul devis', () async {
    final pricing = _Pricing();
    final cart = CartController(cart: MockCartRepository(), pricing: pricing);
    addTearDown(cart.dispose);
    await cart.init();
    pricing.asked.clear();
    cart.setDeliveryContext('k', available: true, zoneId: 'za');
    unawaited(cart.setAddress(_address('a1', 'za')));
    await cart.setZone(_zone('za'));
    expect(pricing.asked, ['za/a1']);
  });

  test(
    'une coupure réseau ne retire pas l’adresse, un changement de zone si',
    () async {
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: _Pricing(),
      );
      addTearDown(cart.dispose);
      await cart.init();
      cart.setDeliveryContext('k', available: true, zoneId: 'za');
      await cart.setAddress(_address('a1', 'za'));
      cart.setDeliveryContext('k', available: false, zoneId: 'za');
      await Future<void>.delayed(Duration.zero);
      expect(cart.addressId, 'a1');
      expect(cart.quoteError, contains('connexion'));
      cart.setDeliveryContext('k', available: true, zoneId: 'zb');
      expect(cart.addressId, isNull);
    },
  );

  test('un favori refusé ne bloque pas la commande', () async {
    final favorites = _FailingFavorites();
    final catalog = CatalogController(
      MockCatalogRepository(),
      favorites: favorites,
    );
    addTearDown(catalog.dispose);
    await catalog.load();
    expect(catalog.canOrder, isTrue);
    expect(await catalog.toggleFavorite('p'), isNotNull);
    expect(catalog.isFavorite('p'), isFalse);
    expect(catalog.canOrder, isTrue);
  });

  testWidgets('une adresse supprimée quitte aussi le panier', (tester) async {
    final delivery = _Delivery();
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: delivery,
    );
    final cart = CartController(
      cart: MockCartRepository(),
      pricing: _Pricing(),
    );
    await session.loadZones();
    await session.loadAddresses();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider.value(value: cart),
          ChangeNotifierProvider(
            create: (_) => CatalogController(MockCatalogRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => OrderController(MockOrderRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => EngagementController(MockEngagementRepository()),
          ),
        ],
        child: const DeliveryContext(child: SizedBox()),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));
    await cart.setAddress(session.addresses.first);
    delivery.saved = [];
    await session.deleteAddress('a1');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(cart.addressId, isNull);
    await tester.pumpWidget(const SizedBox());
    cart.dispose();
    session.dispose();
  });

  testWidgets('la page demandée survit à plusieurs avis de connexion', (
    tester,
  ) async {
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    final router = AppRouter.createRouter(
      session: session,
      initialLocation: AppRoutes.addresses,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider(
            create: (_) =>
                CartController(cart: MockCartRepository(), pricing: _Pricing()),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    String path() => router.routerDelegate.currentConfiguration.uri.path;
    expect(path(), AppRoutes.login);
    session
      ..user = AppUser(
        id: 'u',
        fullName: 'Client Test',
        phone: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      )
      ..isAuthenticated = true;
    session.notifyListeners();
    session.notifyListeners();
    await tester.pumpAndSettle();
    expect(path(), AppRoutes.addresses);
    // Used once: the next sign-in does not come back here.
    expect(session.returnLocation, isNull);
    await tester.pumpWidget(const SizedBox());
    router.dispose();
    session.dispose();
  });
}
