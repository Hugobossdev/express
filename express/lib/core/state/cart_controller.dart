import 'package:flutter/foundation.dart';

import '../config/app_environment.dart';
import '../models/cart_models.dart';
import '../models/order_models.dart';
import '../repositories/repositories.dart';

/// Holds the cart and the server-authoritative checkout quote when an address
/// is selected.
class CartController extends ChangeNotifier {
  CartController(
      {required CartRepository cart, required PricingRepository pricing})
      : _cart = cart,
        _pricing = pricing;

  final CartRepository _cart;
  final PricingRepository _pricing;

  final List<CartItem> _items = [];
  List<CartItem> get items => List.unmodifiable(_items);

  Coupon? coupon;
  String? couponError;
  bool couponLoading = false;

  PriceQuote quote =
      const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
  DeliveryZone? zone;
  String? addressId;
  String? quoteError;
  String? deliverySlot;
  String paymentMethodLabel = AppEnvironment.useDemoData
      ? 'Mobile Money (simulation)'
      : 'Paiement réel non configuré';
  String orderInstructions = '';

  void setOrderInstructions(String value) {
    orderInstructions = value;
  }

  int get count => _items.fold(0, (s, i) => s + i.quantity);
  bool get isEmpty => _items.isEmpty;

  Future<void> init() async {
    final stored = await _cart.load();
    _items
      ..clear()
      ..addAll(stored);
    await _refreshQuote();
  }

  Future<void> setZone(DeliveryZone? value) async {
    zone = value;
    await _refreshQuote();
  }

  Future<void> setAddress(Address? value) async {
    addressId = value?.id;
    await _refreshQuote();
  }

  void setSlot(String? slot) {
    deliverySlot = slot;
    notifyListeners();
  }

  void setPaymentMethod(String label) {
    paymentMethodLabel = label;
    notifyListeners();
  }

  Future<void> addItem(CartItem item) async {
    _items.add(item);
    await _persist();
  }

  Future<void> updateQuantity(String itemId, int quantity) async {
    final index = _items.indexWhere((i) => i.id == itemId);
    if (index == -1) return;
    if (quantity <= 0) {
      _items.removeAt(index);
    } else {
      _items[index] = _items[index].copyWith(quantity: quantity.clamp(1, 20));
    }
    await _persist();
  }

  Future<void> removeItem(String itemId) async {
    _items.removeWhere((i) => i.id == itemId);
    await _persist();
  }

  Future<void> clear() async {
    _items.clear();
    coupon = null;
    deliverySlot = null;
    orderInstructions = '';
    await _persist();
  }

  Future<void> applyCoupon(String code) async {
    couponLoading = true;
    couponError = null;
    notifyListeners();
    try {
      final found = await _pricing.validateCoupon(code);
      if (found == null) {
        couponError = 'Code promotionnel invalide.';
        coupon = null;
      } else {
        coupon = found;
      }
    } catch (e) {
      couponError = 'Impossible de vérifier le code.';
      debugPrint('applyCoupon failed: $e');
    } finally {
      couponLoading = false;
      await _refreshQuote();
    }
  }

  void removeCoupon() {
    coupon = null;
    couponError = null;
    _refreshQuote();
  }

  Set<String> get allergenWarnings {
    final set = <String>{};
    for (final item in _items) {
      set.addAll(item.allergens);
    }
    return set;
  }

  Future<void> _persist() async {
    await _cart.save(_items);
    await _refreshQuote();
  }

  Future<void> _refreshQuote() async {
    quoteError = null;
    try {
      quote = await _pricing.quote(
        items: _items,
        zone: zone,
        addressId: addressId,
        coupon: coupon,
      );
    } catch (error) {
      quoteError = error.toString();
      quote = const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
      debugPrint('quote failed: $error');
    }
    notifyListeners();
  }
}
