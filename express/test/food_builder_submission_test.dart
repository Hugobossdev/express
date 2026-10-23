import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/data/demo_catalog.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/account_state.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

class Pricing extends MockPricingRepository {
  Completer<void> validation = Completer<void>();
  int calls = 0;
  CartItem? validated;
  @override
  Future<void> validateCustomization(CartItem item) {
    calls++;
    validated = item;
    return validation.future;
  }
}

class Cart extends MockCartRepository {
  final writes = <List<CartItem>>[];
  @override
  Future<void> save(List<CartItem> items) async {
    writes.add(List.of(items));
  }
}

FoodBuilderController builder() => FoodBuilderController(
  Product.fromJson({
    ...DemoCatalog.products().first.toJson(),
    'modifierGroups': <Object>[],
    'variants': <Object>[],
  }),
);
void main() {
  test(
    'double submit validates and saves once using captured configuration',
    () async {
      final pricing = Pricing();
      final repo = Cart();
      final cart = CartController(cart: repo, pricing: pricing);
      final b = builder()
        ..setQuantity(2)
        ..setInstructions('Sans sel');
      final pending = b.submit(cart, pricing, validateOnServer: true);
      expect(b.submitting, true);
      expect(await b.submit(cart, pricing, validateOnServer: true), false);
      b.setQuantity(5);
      pricing.validation.complete();
      expect(await pending, true);
      expect(pricing.calls, 1);
      expect(repo.writes.single.single.quantity, 2);
      expect(repo.writes.single.single.note, 'Sans sel');
      expect(repo.writes.single.single, same(pricing.validated));
      expect(b.submitting, false);
    },
  );
  test(
    'account change during validation prevents any save to new account',
    () async {
      final pricing = Pricing();
      final repo = Cart();
      final cart = CartController(cart: repo, pricing: pricing);
      final b = builder();
      final pending = b.submit(cart, pricing, validateOnServer: true);
      cart.resetAccount();
      pricing.validation.complete();
      await expectLater(pending, throwsA(isA<AccountChanged>()));
      expect(repo.writes, isEmpty);
      expect(b.submitting, false);
    },
  );
  test('leaving builder during validation prevents save and notification after dispose', () async {
    final pricing = Pricing();
    final repo = Cart();
    final b = builder();
    final pending = b.submit(
      CartController(cart: repo, pricing: pricing),
      pricing,
      validateOnServer: true,
    );
    b.dispose();
    pricing.validation.complete();
    expect(await pending, false);
    expect(repo.writes, isEmpty);
  });
  test('server refusal releases submission lock and retry succeeds', () async {
    final pricing = Pricing();
    final repo = Cart();
    final cart = CartController(cart: repo, pricing: pricing);
    final b = builder();
    final pending = b.submit(cart, pricing, validateOnServer: true);
    pricing.validation.completeError(StateError('unavailable'));
    await expectLater(pending, throwsStateError);
    expect(repo.writes, isEmpty);
    expect(b.submitting, false);
    pricing.validation = Completer<void>()..complete();
    expect(await b.submit(cart, pricing, validateOnServer: true), true);
    expect(repo.writes.length, 1);
  });
  test(
    'incomplete configuration cannot be submitted programmatically',
    () async {
      final pricing = Pricing();
      final repo = Cart();
      final product = Product.fromJson({
        ...DemoCatalog.products().first.toJson(),
        'modifierGroups': [
          const ModifierGroup(
            id: 'required',
            title: 'Required',
            selection: ModifierSelection.multiple,
            min: 1,
            max: 2,
            options: [],
            step: 1,
          ).toJson(),
        ],
      });
      final b = FoodBuilderController(product);
      expect(
        await b.submit(
          CartController(cart: repo, pricing: pricing),
          pricing,
          validateOnServer: true,
        ),
        false,
      );
      expect(pricing.calls, 0);
      expect(repo.writes, isEmpty);
    },
  );
}
