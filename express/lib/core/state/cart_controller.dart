import 'dart:async';

import 'account_state.dart';

import 'package:flutter/foundation.dart';

import '../config/app_environment.dart';
import '../models/cart_models.dart';
import '../models/order_models.dart';
import '../repositories/repositories.dart';

/// Holds the cart and the server-authoritative checkout quote when an address
/// is selected.
class CartController extends AccountState {
  CartController({
    required CartRepository cart,
    required PricingRepository pricing,
  }) : _cart = cart,
       _pricing = pricing;

  bool loading = false;
  String? loadError;
  int _quoteRevision = 0;
  int _pendingSaves = 0;
  bool get saving => _pendingSaves > 0;
  Future<void> _saveTail = Future<void>.value();
  Timer? _instructionsDebounce;
  bool get readyForCheckout => !loading && !saving && loadError == null;

  void _invalidateQuote() {
    _quoteRevision++;
    _instructionsDebounce?.cancel();
    quote = const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
    quoteError = null;
  }

  @override
  void dispose() {
    _instructionsDebounce?.cancel();
    super.dispose();
  }

  @override
  void resetAccount() {
    invalidateAccount();
    _invalidateQuote();
    _pendingSaves = 0;
    _saveTail = Future<void>.value();
    _items.clear();
    coupon = null;
    couponError = null;
    couponLoading = false;
    quote = const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
    zone = null;
    addressId = null;
    quoteError = null;
    deliverySlot = null;
    requestedTime = null;
    orderInstructions = '';
    paymentMethodLabel = 'Choisir un paiement';
    loading = false;
    loadError = null;
    if (_cart is AccountScopedCartRepository) {
      (_cart as AccountScopedCartRepository).discardGuestCart();
    }
    notifyListeners();
  }

  final CartRepository _cart;
  final PricingRepository _pricing;

  final List<CartItem> _items = [];
  List<CartItem> get items => List.unmodifiable(_items);

  Coupon? coupon;
  String? couponError;
  bool couponLoading = false;

  PriceQuote quote = const PriceQuote(
    subtotal: 0,
    deliveryFee: 0,
    serviceFee: 0,
  );
  DeliveryZone? zone;
  String? addressId;
  String? quoteError;
  String? deliverySlot;
  DateTime? requestedTime;
  String paymentMethodLabel = AppEnvironment.useDemoData
      ? 'Mobile Money (simulation)'
      : 'Paiement réel non configuré';
  String orderInstructions = '';

  void setOrderInstructions(String value) {
    orderInstructions = value;
    _invalidateQuote();
    notifyListeners();
    _instructionsDebounce = Timer(
      const Duration(milliseconds: 350),
      _refreshQuote,
    );
  }

  int get count => _items.fold(0, (s, i) => s + i.quantity);
  bool get isEmpty => _items.isEmpty;

  Future<void> init() async {
    if (saving || loading) return;
    final epoch = accountEpoch;
    _invalidateQuote();
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final stored = await accountRequest(() => _cart.load());
      _items
        ..clear()
        ..addAll(stored);
      await _refreshQuote();
    } on AccountChanged {
      return;
    } catch (error) {
      if (isCurrentAccount(epoch)) {
        loadError = 'Impossible de charger ton panier. Réessaie.';
      }
    } finally {
      if (isCurrentAccount(epoch)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void _ensureLoaded() {
    if (loading || loadError != null) {
      throw StateError('Recharge ton panier avant de le modifier.');
    }
  }

  Future<void> reorder(Future<void> Function() request) => _mutate(
    (_) {},
    clearCheckout: true,
    replacement: () async {
      await request();
      return accountRequest(() => _cart.load());
    },
  );

  Future<void> refreshQuote() => _refreshQuote();

  Future<void> setZone(DeliveryZone? value) async {
    zone = value;
    await _refreshQuote();
  }

  Future<void> setAddress(Address? value) async {
    addressId = value?.id;
    await _refreshQuote();
  }

  Future<void> setRequestedTime(DateTime? value) async {
    requestedTime = value;
    deliverySlot = value == null
        ? 'Au plus vite'
        : '${value.day}/${value.month}/${value.year} à ${value.hour.toString().padLeft(2, "0")}:${value.minute.toString().padLeft(2, "0")}';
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

  Future<void> addItem(CartItem item) => _mutate((items) => items.add(item));

  Future<void> updateQuantity(String itemId, int quantity) => _mutate((items) {
    final index = items.indexWhere((i) => i.id == itemId);
    if (index == -1) return;
    if (quantity <= 0) {
      items.removeAt(index);
    } else {
      items[index] = items[index].copyWith(quantity: quantity.clamp(1, 20));
    }
  });

  Future<void> removeItem(String itemId) =>
      _mutate((items) => items.removeWhere((i) => i.id == itemId));

  Future<void> clear() =>
      _mutate((items) => items.clear(), clearCheckout: true);

  Future<void> _mutate(
    void Function(List<CartItem>) change, {
    bool clearCheckout = false,
    Future<List<CartItem>> Function()? replacement,
  }) {
    final epoch = accountEpoch;
    _pendingSaves++;
    _invalidateQuote();
    notifyListeners();
    final operation = _saveTail
        .then((_) async {
          checkAccount(epoch);
          _ensureLoaded();
          final next = List<CartItem>.of(_items);
          change(next);
          try {
            final saved = await accountRequest(() async {
              if (replacement != null) return replacement();
              await _cart.save(List.unmodifiable(next));
              return next;
            });
            _items
              ..clear()
              ..addAll(saved);
            if (clearCheckout) {
              coupon = null;
              deliverySlot = null;
              requestedTime = null;
              orderInstructions = '';
            }
          } on AccountChanged {
            rethrow;
          } catch (_) {
            loadError = 'Sauvegarde non confirmée. Recharge le panier pour vérifier son état avant de continuer.';
            rethrow;
          }
        })
        .whenComplete(() async {
          if (isCurrentAccount(epoch)) {
            _pendingSaves--;
            if (!saving && loadError == null) await _refreshQuote();
            notifyListeners();
          }
        });
    _saveTail = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return operation;
  }

  Future<void> applyCoupon(String code) async {
    final epoch = accountEpoch;
    couponLoading = true;
    couponError = null;
    notifyListeners();
    try {
      final found = await accountRequest(() => _pricing.validateCoupon(code));
      if (found == null) {
        couponError = 'Code promotionnel invalide.';
        coupon = null;
      } else {
        coupon = found;
      }
    } catch (e) {
      if (e is AccountChanged) return;
      couponError = 'Impossible de vérifier le code.';
      debugPrint('applyCoupon failed: $e');
    } finally {
      if (isCurrentAccount(epoch)) {
        couponLoading = false;
        await _refreshQuote();
      }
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

  Future<void> _refreshQuote() async {
    _instructionsDebounce?.cancel();
    if (saving || loadError != null) return;
    final epoch = accountEpoch;
    final revision = ++_quoteRevision;
    quoteError = null;
    quote = const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
    notifyListeners();
    try {
      final result = await accountRequest(
        () => _pricing.quote(
          items: List.unmodifiable(_items),
          zone: zone,
          addressId: addressId,
          coupon: coupon,
          requestedTime: requestedTime,
          instructions: orderInstructions,
        ),
      );
      if (revision != _quoteRevision) return;
      quote = result;
    } catch (error) {
      if (!isCurrentAccount(epoch) || revision != _quoteRevision) return;
      quoteError = error.toString();
    }
    if (isCurrentAccount(epoch) && revision == _quoteRevision) {
      notifyListeners();
    }
  }
}
