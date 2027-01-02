import '../models/availability.dart';
import '../models/cart_models.dart';
import '../models/group_order.dart';
import '../models/order_models.dart';
import '../repositories/groups_repository.dart';
import '../repositories/http_api_client.dart';
import '../repositories/repositories.dart';
import 'cart_controller.dart';
import 'group_controller.dart';
import 'group_slots.dart';

/// Les plats du groupe au moment de payer. Mêmes écrans qu'un panier ordinaire, mais
/// chaque devis verrouille le groupe, et le panier de la personne n'est jamais touché.
class GroupCheckout extends CartController {
  GroupCheckout(GroupController group, PricingRepository pricing)
    : _label = group.group!.slotLabel,
      super(
        cart: HeldCart(_dishes(group.group!)),
        pricing: _GroupPricing(group, pricing),
      ) {
    final shown = group.group!;
    addressId = shown.addressId;
    if (shown.requestedTime case final start?) {
      // Le jour ne sert qu'à ouvrir la bonne page des créneaux ; le texte vient du serveur.
      slot = _proposed = DeliverySlot(
        startsAt: start,
        date: start.toUtc().toIso8601String().substring(0, 10),
        startTime: '',
        endTime: '',
      );
    }
    if (shown.quote?.couponCode case final code?) {
      coupon = Coupon(code: code, label: 'code déjà saisi');
    }
    init();
  }

  final String? _label;
  DeliverySlot? _proposed;

  static List<CartItem> _dishes(GroupOrder group) => [
    for (final member in group.members)
      for (final line in member.lines) ?line.item,
  ];

  @override
  String get deliverySlot => slot != null && slot == _proposed
      ? _label ?? super.deliverySlot
      : super.deliverySlot;

  @override
  String get heldLabel => 'Revoir la commande du groupe';

  /// Tout le monde a choisi dans le menu d'une cuisine : pas d'autre à proposer.
  @override
  KitchenAlternative? get alternative => null;

  @override
  Future<void> loadAvailability({String? date, DeliverySlot? wanted}) =>
      super.loadAvailability(
        date: date ?? (availability == null ? slot?.date : null),
        wanted: wanted,
      );
}

/// Le devis d'un groupe, c'est son verrouillage.
class _GroupPricing implements PricingRepository {
  _GroupPricing(this._group, this._pricing);
  final GroupController _group;
  final PricingRepository _pricing;
  Future<void> _previous = Future.value();

  /// Un verrouillage après l'autre : le dernier demandé est celui qui reste.
  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) {
    final sent = _previous.then((_) => _lock(requestedTime, coupon?.code));
    _previous = sent.then((_) {}, onError: (_) {});
    return sent;
  }

  Future<PriceQuote> _lock(DateTime? requestedTime, String? couponCode) async {
    await _group.lock(slot: GroupSlot(requestedTime), couponCode: couponCode);
    final group = _group.group, quote = group?.quote, totals = group?.totals;
    if (quote == null || totals == null) {
      throw const ApiException('Le groupe a changé. Recalcule le devis.');
    }
    return PriceQuote(
      quoteId: quote.id,
      expiresAt: quote.expiresAt,
      validFor: quote.validFor,
      subtotal: totals.subtotal,
      deliveryFee: totals.deliveryFee,
      serviceFee: totals.serviceFee,
      discount: totals.discount,
      serverTotal: totals.total,
      items: GroupCheckout._dishes(group!),
    );
  }

  @override
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  }) => _pricing.availability(
    items: items,
    addressId: addressId,
    date: date,
    requestedTime: requestedTime,
    couponCode: couponCode,
  );

  @override
  Future<Coupon?> validateCoupon(String code) => _pricing.validateCoupon(code);

  @override
  Future<void> validateCustomization(CartItem item) =>
      _pricing.validateCustomization(item);
}
