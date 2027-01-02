import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/availability.dart';
import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/order_models.dart';
import '../repositories/http_api_client.dart';
import '../repositories/repositories.dart';
import '../validation/user_error_message.dart';

enum CartChoice { merge, account, guest }

class CartController extends ChangeNotifier {
  CartController({required this._cart, required this._pricing});
  final CartRepository _cart;
  final PricingRepository _pricing;
  List<CartItem> _items = [], _guest = [];
  List<CartItem> get items => List.unmodifiable(_items);
  bool busy = false,
      quoteLoading = false,
      initialized = false,
      _disposed = false;
  int _quoteGeneration = 0;
  Timer? _expiry;

  /// Quote freshness is measured with a monotonic stopwatch from reception,
  /// minus a margin for the request that will use it, so a phone clock that
  /// is wrong (or changed) cannot make a valid quote look expired, or the
  /// reverse.
  final Stopwatch _quoteAge = Stopwatch();
  Duration? _quoteValidity;
  static const _quoteMargin = Duration(seconds: 15);
  static const quoteExpiredMessage =
      'Le devis a expiré. Recalcule-le avant de payer.';

  bool get _quoteFresh {
    final validity = _quoteValidity;
    if (validity != null) return _quoteAge.elapsed < validity;
    return quote.expiresAt?.isAfter(DateTime.now()) == true;
  }

  bool _resetOptionsOnRetry = false;
  final Set<String> _consumedOrders = {};
  String? _pendingConsumption;

  /// Remove only the lines captured by the financial attempt, preserving later additions.
  Future<void> consumeCreatedOrder(
    String orderId,
    List<OrderItem> orderedItems,
  ) async {
    // A group order is paid without anything taken from this cart.
    if (orderedItems.isEmpty || _consumedOrders.contains(orderId)) return;
    if (_pendingConsumption == orderId && hasPendingMutation) {
      await retryPending();
      if (_consumedOrders.contains(orderId)) return;
      throw ApiException(syncError ?? 'Vérifie la mise à jour du panier.');
    }
    if (hasPendingMutation || busy) {
      throw const ApiException('Vérifie d’abord le panier en attente.');
    }
    // A line recomposed since the attempt is a new wish: it stays.
    final quantities = {
      for (final item in orderedItems) (item.id, item.details): item.quantity,
    };
    final remaining = <CartItem>[];
    for (final item in _items) {
      final quantity =
          item.quantity - (quantities[(item.id, item.summaryLine)] ?? 0);
      if (quantity > 0) remaining.add(item.copyWith(quantity: quantity));
    }
    _pendingConsumption = orderId;
    try {
      if (await _save(remaining)) {
        _consumedOrders.add(orderId);
        _pendingConsumption = null;
        if (remaining.isEmpty) _resetOrderOptions();
      }
    } catch (_) {
      if (!hasPendingMutation) _pendingConsumption = null;
      rethrow;
    }
  }

  String? syncError, quoteError, couponError, addressId;
  bool couponLoading = false;
  Coupon? coupon;
  DeliveryZone? zone;

  /// Les repas inclus du dernier devis, gardés à l'écran pendant le suivant.
  IncludedMeals? includedMeals;

  /// Nombre choisi par le client ; null : le plus possible.
  int? _mealsWanted;

  /// Des plats tenus ailleurs que dans le panier personnel, qui n'est alors ni
  /// vidé ni modifié : le bouton qui y ramène depuis le paiement.
  String? get heldLabel => null;

  /// Chosen delivery window; null means as soon as possible.
  DeliverySlot? slot;
  DateTime? get requestedTime => slot?.startsAt;
  String get deliverySlot {
    final chosen = slot;
    if (chosen == null) return 'Dès que possible';
    final day = chosen.date.split('-').reversed.join('/');
    return '$day, ${chosen.label}';
  }

  /// Another kitchen the customer agreed to. The basket stays the one of the
  /// address's kitchen: the server translates its lines in every quote.
  KitchenAlternative? accepted;
  KitchenAlternative? _offer;

  /// Full window the customer touched: it is asked elsewhere, not selected.
  DeliverySlot? wanted;

  /// Another kitchen for what the customer wants now, not for an older choice.
  KitchenAlternative? get alternative =>
      _offer?.slot?.startsAt == (wanted ?? slot)?.startsAt ? _offer : null;

  /// Lines at the price of the kitchen that will cook them.
  List<CartItem> get quotedItems =>
      accepted == null ? _items : quote.items ?? _items;

  Future<void> acceptAlternative() async {
    final offer = alternative;
    if (offer == null || busy) return;
    accepted = offer;
    slot = offer.slot;
    wanted = null;
    _offer = null;
    await refreshQuote();
  }

  /// Declines the offer, or goes back on an agreement: the offer then returns.
  Future<void> keepKitchen() async {
    final agreed = accepted;
    _offer = agreed;
    wanted = null;
    if (agreed == null) return notifyListeners();
    accepted = null;
    slot = null;
    await refreshQuote();
  }

  DeliveryAvailability? availability;
  bool availabilityLoading = false;
  String? availabilityError;
  String? _availabilityDay;
  int _availabilityGeneration = 0;

  /// What was read no longer matches the basket, the address or the time of
  /// day; an answer still in flight is ignored. The slot picker reads again.
  void forgetAvailability() {
    _availabilityGeneration++;
    availability = null;
    _offer = null;
    wanted = null;
    availabilityLoading = false;
    availabilityError = null;
  }

  /// Reads the windows of [date], or of the last day looked at. [wanted] is a
  /// full window to look for in another kitchen.
  Future<void> loadAvailability({String? date, DeliverySlot? wanted}) async {
    final address = addressId;
    if (address == null || isEmpty || busy) return;
    final generation = ++_availabilityGeneration;
    _availabilityDay = date ?? _availabilityDay;
    this.wanted = wanted;
    _offer = null;
    availabilityLoading = true;
    availabilityError = null;
    notifyListeners();
    try {
      final result = await _pricing.availability(
        items: List.of(_items),
        addressId: address,
        date: _availabilityDay,
        requestedTime: (wanted ?? slot)?.startsAt,
        couponCode: coupon?.code,
      );
      if (generation != _availabilityGeneration) return;
      availability = result;
      _offer = result.alternative;
    } catch (e) {
      if (generation != _availabilityGeneration) return;
      availabilityError = userErrorMessage(
        e,
        fallback: 'Les créneaux n’ont pas pu être chargés. Réessaie.',
      );
    }
    availabilityLoading = false;
    notifyListeners();
  }

  String paymentMethodLabel = 'Paiement sécurisé';
  String orderInstructions = '';
  PriceQuote quote = const PriceQuote(
    subtotal: 0,
    deliveryFee: 0,
    serviceFee: 0,
  );
  bool get hasPendingMutation => _cart.hasPendingMutation;
  bool get needsChoice => _guest.isNotEmpty;
  String? contextKitchenId, contextZoneId;
  bool contextAvailable = true;
  bool additionsAllowed = true;
  void setAdditionsAllowed(bool value) {
    if (additionsAllowed == value) return;
    additionsAllowed = value;
    notifyListeners();
  }

  bool incompatible(CartItem item) =>
      contextKitchenId != null && item.kitchenId != contextKitchenId;
  bool get hasIncompatibleItems => _items.any(incompatible);
  bool get couponValidated =>
      coupon != null && quote.quoteId != null && quoteError == null;
  void setDeliveryContext(
    String? kitchenId, {
    required bool available,
    String? zoneId,
  }) {
    if (contextKitchenId == kitchenId &&
        contextAvailable == available &&
        contextZoneId == zoneId) {
      return;
    }
    // A zone that is only unverified (network cut) keeps the chosen address.
    if (contextKitchenId != kitchenId || contextZoneId != zoneId) {
      addressId = null;
      _resetSlot();
    }
    contextKitchenId = kitchenId;
    contextZoneId = zoneId;
    contextAvailable = available;
    _invalidate();
    unawaited(refreshQuote());
  }

  bool get readyToPay =>
      contextAvailable &&
      !hasIncompatibleItems &&
      initialized &&
      !busy &&
      !needsChoice &&
      !quoteLoading &&
      quoteError == null &&
      syncError == null &&
      !isEmpty &&
      quote.quoteId != null &&
      _quoteFresh;
  int get count => _items.fold(0, (n, item) => n + item.quantity);
  bool get isEmpty => _items.isEmpty;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _quoteGeneration++;
    _expiry?.cancel();
    super.dispose();
  }

  /// Renseigné quand le serveur a refusé des compositions de l'invité à la connexion.
  String? guestRejectedNotice;

  Future<void> init({List<CartItem> guestItems = const []}) async {
    _guest = await _validateGuestCustomizations(guestItems);
    // Tout refusé par le serveur : plus rien à restaurer, la copie disque part.
    if (guestItems.isNotEmpty && _guest.isEmpty) _guestDone();
    await reload();
  }

  /// Le serveur fait foi : chaque ligne personnalisée de l'invité est validée
  /// à la connexion. Seul un refus explicite (400/409) écarte la ligne ; toute
  /// autre erreur la garde et le devis tranchera.
  Future<List<CartItem>> _validateGuestCustomizations(
    List<CartItem> items,
  ) async {
    guestRejectedNotice = null;
    final kept = <CartItem>[];
    String? reason;
    for (final item in items) {
      if (item.modifiers.isEmpty && item.removals.isEmpty) {
        kept.add(item);
        continue;
      }
      try {
        await _pricing.validateCustomization(item);
        kept.add(item);
      } on ApiException catch (e) {
        if (e.statusCode == 400 || e.statusCode == 409) {
          reason ??= e.message;
        } else {
          kept.add(item);
        }
      } catch (_) {
        kept.add(item);
      }
    }
    if (reason != null) {
      guestRejectedNotice =
          'Une composition de ton panier n’est plus disponible : $reason';
    }
    return kept;
  }

  /// Le panier invité est réglé (enregistré, écarté ou refusé) : la copie
  /// disque n'a plus lieu d'être. Avant, elle survit à un arrêt de l'app.
  void _guestDone() {
    _guest = [];
    unawaited(_cart.clearGuestStore());
  }

  Future<void> reload() async {
    if (busy) return;
    busy = true;
    syncError = null;
    _invalidate();
    try {
      final snapshot = await _cart.loadSnapshot();
      if (_disposed) return;
      _resetOptionsOnRetry = false;
      _items = snapshot.items;
      initialized = true;
      // Even an empty account cart must validate the guest selection server-side.
      if (_items.isEmpty && _guest.isNotEmpty) {
        final saved = await _cart.saveSnapshot(_guest);
        if (_disposed) return;
        _items = saved.items;
        _guestDone();
      }
    } catch (e) {
      if (!hasPendingMutation) _resetOptionsOnRetry = false;
      if (!_disposed) syncError = _message(e);
    } finally {
      busy = false;
      if (!_disposed) await refreshQuote();
    }
  }

  Future<void> resolve(CartChoice choice) async {
    if (choice == CartChoice.account) {
      _guestDone();
      syncError = null;
      await refreshQuote();
      return;
    }
    final proposed = choice == CartChoice.merge
        ? [..._items, ..._guest]
        : List<CartItem>.of(_guest);
    if (proposed.length > 100) {
      syncError = 'Le panier dépasse 100 lignes. Conserve un panier puis ajuste les articles.';
      notifyListeners();
      return;
    }
    // Guest identifiers never overwrite an existing line on merge.
    final ids = <String>{};
    final unique = proposed.map((item) {
      if (ids.add(item.id)) return item;
      return CartItem.fromJson({
        ...item.toJson(),
        'id': HttpApiClient.newIdempotencyKey(),
      });
    }).toList();
    if (await _save(unique)) _guestDone();
    notifyListeners();
  }

  Future<void> retryPending() async {
    if (busy) return;
    busy = true;
    _invalidate();
    try {
      final saved = await _cart.retryPending();
      if (_disposed) return;
      _items = saved.items;
      if (_pendingConsumption != null) {
        _consumedOrders.add(_pendingConsumption!);
        _pendingConsumption = null;
        if (_items.isEmpty) _resetOrderOptions();
      }
      if (_resetOptionsOnRetry) _resetOrderOptions();
      _resetOptionsOnRetry = false;
      _guestDone();
      syncError = null;
      initialized = true;
    } catch (e) {
      if (!hasPendingMutation) _resetOptionsOnRetry = false;
      if (!_disposed) syncError = _message(e);
    } finally {
      busy = false;
      if (!_disposed) await refreshQuote();
    }
  }

  void _invalidate() {
    _expiry?.cancel();
    _quoteGeneration++;
    quote = _indicativeQuote;
    accepted = null;
    forgetAvailability();
    notifyListeners();
  }

  void _resetSlot() {
    slot = null;
    accepted = null;
    _availabilityDay = null;
    forgetAvailability();
  }

  Future<void> setZone(DeliveryZone? value) async {
    zone = value;
    await refreshQuote();
  }

  Future<void> setAddress(Address? value) async {
    // Another address may depend on another kitchen, hours and travel time.
    if (addressId != value?.id) _resetSlot();
    addressId = value?.id;
    await refreshQuote();
  }

  Future<void> setIncludedMeals(int count) async {
    _mealsWanted = count;
    await refreshQuote();
  }

  Future<void> setSlot(DeliverySlot? value) async {
    slot = value;
    accepted = null;
    wanted = null;
    await refreshQuote();
  }

  void setOrderInstructions(String value) {
    orderInstructions = value;
  }

  void setPaymentMethod(String label) {
    paymentMethodLabel = label;
    notifyListeners();
  }

  Future<bool> _save(List<CartItem> proposed) async {
    if (_disposed) return false;
    if (busy) {
      throw const ApiException('Une mise à jour du panier est en cours.');
    }
    if (hasPendingMutation) {
      throw const ApiException('Vérifie d’abord l’enregistrement en attente.');
    }
    busy = true;
    syncError = null;
    _invalidate();
    try {
      final saved = await _cart.saveSnapshot(proposed);
      if (_disposed) return false;
      _items = saved.items;
      initialized = true;
      return true;
    } catch (e) {
      if (!_disposed) syncError = _message(e);
      rethrow;
    } finally {
      busy = false;
      if (!_disposed) await refreshQuote();
    }
  }

  /// Re-saves the cart for the current zone. Plain dishes that belong to another
  /// kitchen are replaced by the linked dish ([Product.offerId]) of the current one
  /// found in [catalog]. Returns how many items could not be matched and stay
  /// flagged: customised dishes, variants and dishes absent from this kitchen.
  Future<int> revalidateContext({List<Product> catalog = const []}) async {
    var unmatched = 0;
    final next = <CartItem>[];
    for (final item in _items) {
      if (!incompatible(item)) {
        next.add(item);
        continue;
      }
      final twin =
          item.variantId == null &&
              item.modifiers.isEmpty &&
              item.removals.isEmpty
          ? catalog
                .where(
                  (p) =>
                      item.offerId != null &&
                      p.offerId == item.offerId &&
                      p.kitchenId == contextKitchenId &&
                      p.available &&
                      !p.configurable &&
                      !p.isCake,
                )
                .firstOrNull
          : null;
      if (twin == null) {
        unmatched++;
        next.add(item);
      } else {
        next.add(
          CartItem.fromBuilder(
            id: item.id,
            product: twin,
            variant: null,
            modifiers: const [],
            quantity: item.quantity,
            note: item.note,
          ),
        );
      }
    }
    await _save(next);
    return unmatched;
  }

  Future<void> addItem(CartItem item) async {
    if (!additionsAllowed || !contextAvailable || incompatible(item)) {
      throw const ApiException(
        'Actualise le catalogue et vérifie la zone avant d’ajouter un article.',
      );
    }
    // The account cart must be read first, or this save would replace it.
    if (!initialized) await reload();
    if (!initialized) {
      throw ApiException(
        syncError ?? 'Ton panier se charge. Réessaie dans un instant.',
      );
    }
    if (needsChoice) {
      throw const ApiException('Choisis d’abord le panier à conserver.');
    }
    // The same plate twice is one line of two; anything the kitchen would
    // read differently stays apart.
    final key = item.recipeKey;
    final same = _items
        .where((i) => i.recipeKey == key && i.quantity + item.quantity <= 20)
        .firstOrNull;
    await _save([
      for (final i in _items)
        identical(i, same)
            ? i.copyWith(quantity: i.quantity + item.quantity)
            : i,
      if (same == null) item,
    ]);
  }

  Future<void> updateQuantity(String id, int quantity) async {
    await _save([
      for (final item in _items)
        if (item.id != id)
          item
        else if (quantity > 0)
          item.copyWith(quantity: quantity.clamp(1, 20)),
    ]);
  }

  Future<void> replaceItem(CartItem original, CartItem replacement) async {
    if (needsChoice) {
      throw const ApiException('Choisis d’abord le panier à conserver.');
    }
    final current = _items.where((item) => item.id == original.id).firstOrNull;
    if (current == null || _composition(current) != _composition(original)) {
      throw const ApiException(
        'Cet article a changé. Rouvre-le depuis le panier.',
      );
    }
    if (replacement.id != original.id ||
        replacement.productId != original.productId) {
      throw const ApiException('Article de remplacement invalide.');
    }
    await _save([
      for (final item in _items) item.id == original.id ? replacement : item,
    ]);
  }

  /// What the customer composed, without the timestamps the server rewrites
  /// on every quote: a re-quote while the builder is open is not a change.
  static String _composition(CartItem item) => jsonEncode(
    item.toJson()
      ..remove('createdAt')
      ..remove('updatedAt'),
  );

  Future<void> removeItem(String id) async {
    await _save(_items.where((i) => i.id != id).toList());
  }

  /// Puts back a line the customer has just removed, at its former position.
  /// The server re-validates price and availability like any other save.
  Future<void> restoreItem(CartItem item, int index) async {
    if (needsChoice) {
      throw const ApiException('Choisis d’abord le panier à conserver.');
    }
    if (_items.any((i) => i.id == item.id)) return;
    final next = [..._items]..insert(index.clamp(0, _items.length), item);
    await _save(next);
  }

  void _resetOrderOptions() {
    coupon = null;
    includedMeals = null;
    _mealsWanted = null;
    _resetSlot();
    orderInstructions = '';
  }

  Future<void> clear() async {
    if (hasPendingMutation) {
      throw const ApiException('Vérifie d’abord l’enregistrement en attente.');
    }
    try {
      if (await _save([])) {
        _resetOrderOptions();
        await refreshQuote();
      }
    } catch (e) {
      _resetOptionsOnRetry = hasPendingMutation;
      rethrow;
    }
  }

  Future<void> reorder(String orderId) async {
    if (busy || needsChoice || hasPendingMutation) {
      throw const ApiException('Confirme le panier avant de recommander.');
    }
    busy = true;
    syncError = null;
    _invalidate();
    try {
      final snapshot = await _cart.reorder(orderId);
      if (_disposed) return;
      _items = snapshot.items;
      _resetOrderOptions();
    } catch (e) {
      _resetOptionsOnRetry = hasPendingMutation;
      if (!_disposed) syncError = _message(e);
      rethrow;
    } finally {
      busy = false;
      if (!_disposed) await refreshQuote();
    }
  }

  Future<void> applyCoupon(String code) async {
    if (couponLoading) return;
    couponLoading = true;
    couponError = null;
    _invalidate();
    try {
      final value = await _pricing.validateCoupon(code);
      if (_disposed) return;
      coupon = value;
      // L'un ou l'autre : le code saisi en dernier l'emporte.
      if (value != null) _mealsWanted = null;
      if (value == null) couponError = 'Code promotionnel invalide.';
    } catch (_) {
      couponError = 'Impossible de vérifier le code.';
    } finally {
      couponLoading = false;
      if (!_disposed) await refreshQuote();
    }
  }

  void removeCoupon() {
    coupon = null;
    couponError = null;
    unawaited(refreshQuote());
  }

  /// Those of the dishes really cooked: another kitchen has its own recipes.
  Set<String> get allergenWarnings =>
      accepted?.allergens ?? _items.expand((item) => item.allergens).toSet();
  PriceQuote get _indicativeQuote => PriceQuote(
    subtotal: _items.fold(0, (sum, item) => sum + item.lineTotal),
    deliveryFee: 0,
    serviceFee: 0,
  );
  Future<void> refreshQuote() async {
    _expiry?.cancel();
    final generation = ++_quoteGeneration;
    quote = _indicativeQuote;
    quoteError = null;
    quoteLoading = true;
    notifyListeners();
    try {
      if (!contextAvailable) {
        throw const ApiException(
          'Zone de livraison non vérifiée ou indisponible. Vérifie ta connexion ou choisis une autre zone.',
        );
      }
      if (hasIncompatibleItems) {
        throw const ApiException(
          'Le panier contient des articles non livrables dans la zone sélectionnée.',
        );
      }
      // Address, zone and time set together ask for one quote, not one each.
      await Future<void>.value();
      if (_disposed || generation != _quoteGeneration) return;
      final result = await _requestQuote(coupon, _mealsWanted);
      if (!_disposed && generation == _quoteGeneration) {
        _applyQuote(result, generation);
      }
    } catch (e) {
      if (_disposed || generation != _quoteGeneration) return;
      final rejected = coupon, meals = _mealsWanted ?? 0;
      // A server refusal with a code applied: if the same cart prices without
      // it, the code was the cause, so drop it instead of blocking checkout.
      // Likewise for included meals used elsewhere since they were chosen.
      if ((rejected != null || meals > 0) &&
          e is ApiException &&
          e.statusCode != null &&
          e.statusCode! < 500) {
        try {
          final result = await _requestQuote(null, null);
          if (_disposed || generation != _quoteGeneration) return;
          if (meals > 0) {
            // Never more meals than the customer chose: report the refusal instead.
            if ((result.includedMeals?.used ?? 0) > meals) rethrow;
            _mealsWanted = null;
          }
          if (rejected != null) {
            coupon = null;
            couponError = e.code == 'COUPON_INVALID'
                ? e.message
                : 'Code « ${rejected.code} » refusé : invalide, expiré ou épuisé.';
          }
          _applyQuote(result, generation);
          return;
        } catch (_) {
          // Still refused without the code: report the original error.
        }
      }
      quoteError = _message(e);
      final refused = e is ApiException && (e.statusCode ?? 500) < 500;
      // The windows on screen are out of date: they are read again.
      if (refused &&
          (accepted != null ||
              e.code == 'SLOT_FULL' ||
              e.code == 'SLOT_TOO_SOON')) {
        accepted = null;
        forgetAvailability();
      }
    } finally {
      if (!_disposed && generation == _quoteGeneration) {
        quoteLoading = false;
        notifyListeners();
      }
    }
  }

  Future<PriceQuote> _requestQuote(Coupon? withCoupon, int? meals) =>
      _pricing.quote(
        items: List.of(_items),
        zone: zone,
        addressId: addressId,
        coupon: withCoupon,
        requestedTime: requestedTime,
        kitchenId: accepted?.kitchenId,
        includedMeals: meals,
      );

  void _applyQuote(PriceQuote result, int generation) {
    quote = result;
    includedMeals = result.includedMeals;
    if (result.items != null && accepted == null) {
      _items = List.of(result.items!);
    }
    final validFor = result.validFor;
    _quoteValidity = validFor == null ? null : validFor - _quoteMargin;
    _quoteAge
      ..reset()
      ..start();
    final delay =
        _quoteValidity ?? result.expiresAt?.difference(DateTime.now());
    if (delay != null) {
      if (delay.isNegative) {
        quoteError = quoteExpiredMessage;
      } else {
        _expiry = Timer(delay, () {
          if (!_disposed && generation == _quoteGeneration) {
            quoteError = quoteExpiredMessage;
            // Read at least as long ago as the quote.
            forgetAvailability();
            notifyListeners();
          }
        });
      }
    }
  }

  String _message(Object e) => e is ApiException
      ? apiErrorMessage(e)
      : 'Le panier n’a pas été confirmé. Réessaie ou recharge-le.';
}
