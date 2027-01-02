import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';

import 'fixtures/mock_repositories.dart';

/// Server pricing that refuses any coupon, and optionally everything.
class _RefusingPricing extends MockPricingRepository {
  _RefusingPricing({this.refuseAll = false});
  final bool refuseAll;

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
    if (refuseAll) {
      throw const ApiException(
        'La cuisine est complète pour le moment.',
        statusCode: 409,
        code: 'CONFLICT',
      );
    }
    if (coupon != null) {
      // Pre-release backend: English text, generic code.
      throw const ApiException(
        'Coupon invalid or exhausted',
        statusCode: 400,
        code: 'VALIDATION_ERROR',
      );
    }
    return const PriceQuote(
      subtotal: 3000,
      deliveryFee: 500,
      serviceFee: 0,
      quoteId: 'q1',
    );
  }

  @override
  Future<Coupon?> validateCoupon(String code) async =>
      Coupon(code: code.trim().toUpperCase(), label: 'À confirmer');
}

Future<CartController> _cartWith(_RefusingPricing pricing) async {
  final cart = CartController(cart: MockCartRepository(), pricing: pricing);
  await cart.init();
  await cart.addItem(
    CartItem.fromBuilder(
      id: 'line-1',
      product: Product(
        id: 'p1',
        name: 'Bol',
        shortDescription: '',
        description: '',
        categoryId: 'c',
        basePrice: 3000,
        imageAsset: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
      variant: null,
      modifiers: const [],
      quantity: 1,
    ),
  );
  return cart;
}

void main() {
  test(
    'a refused coupon is dropped and the cart is priced without it',
    () async {
      final cart = await _cartWith(_RefusingPricing());
      await cart.applyCoupon('test123');

      expect(cart.coupon, isNull);
      expect(cart.couponError, contains('TEST123'));
      expect(cart.quoteError, isNull);
      expect(cart.quote.quoteId, 'q1');
      expect(cart.quote.deliveryFee, 500);
      cart.dispose();
    },
  );

  test(
    'a failure unrelated to the coupon keeps the code and the error',
    () async {
      final cart = await _cartWith(_RefusingPricing(refuseAll: true));
      await cart.applyCoupon('test123');

      expect(cart.coupon?.code, 'TEST123');
      expect(cart.couponError, isNull);
      expect(cart.quoteError, 'La cuisine est complète pour le moment.');
      cart.dispose();
    },
  );

  test(
    'technical server failures read in French, refusals keep their text',
    () {
      expect(
        apiErrorMessage(
          const ApiException('SasPay unavailable', statusCode: 503),
        ),
        startsWith('Service momentanément indisponible'),
      );
      expect(
        apiErrorMessage(
          const ApiException('boom', statusCode: 500, code: 'INTERNAL_ERROR'),
        ),
        'Une erreur est survenue. Réessaie dans un instant.',
      );
      expect(
        apiErrorMessage(
          const ApiException('Too many', statusCode: 429, code: 'RATE_LIMITED'),
        ),
        startsWith('Trop de tentatives'),
      );
      expect(
        apiErrorMessage(
          const ApiException('Stock insuffisant.', statusCode: 409),
        ),
        'Stock insuffisant.',
      );
    },
  );
}
