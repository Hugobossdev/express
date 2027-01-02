import '../models/availability.dart';
import '../models/cart_models.dart';
import '../models/meal_week.dart';
import '../models/order_models.dart';
import '../repositories/meals_repository.dart';
import '../repositories/repositories.dart';
import '../utils/formatters.dart';
import 'cart_controller.dart';
import 'group_slots.dart';

/// Un repas prévu au moment de payer : mêmes écrans qu'un panier ordinaire, avec ses
/// plats, son adresse et sa plage. Le panier de la personne n'est jamais touché.
class MealCheckout extends CartController {
  MealCheckout(this.meal, MealsRepository meals, PricingRepository pricing)
    : super(
        cart: HeldCart(meal.dishes),
        pricing: _MealPricing(meal, meals, pricing),
      ) {
    addressId = meal.addressId;
    init();
  }
  final PlannedMeal meal;

  @override
  String get heldLabel => 'Revoir le repas';

  @override
  String get deliverySlot => '${Formatters.day(meal.date)}, ${meal.slotLabel}';
}

/// Le devis d'un repas prévu ; le serveur en connaît déjà les plats, l'adresse et l'heure.
class _MealPricing implements PricingRepository {
  _MealPricing(this._meal, this._meals, this._pricing);
  final PlannedMeal _meal;
  final MealsRepository _meals;
  final PricingRepository _pricing;

  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
    String? kitchenId,
    int? includedMeals,
  }) => _meals.quote(
    _meal,
    couponCode: coupon?.code,
    includedMeals: includedMeals,
  );

  /// La plage est celle du repas : elle se change dans la semaine, pas ici.
  @override
  Future<DeliveryAvailability> availability({
    required List<CartItem> items,
    required String addressId,
    String? date,
    DateTime? requestedTime,
    String? couponCode,
  }) => throw UnsupportedError('repas prévu');

  @override
  Future<Coupon?> validateCoupon(String code) => _pricing.validateCoupon(code);

  @override
  Future<void> validateCustomization(CartItem item) =>
      _pricing.validateCustomization(item);
}
