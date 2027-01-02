import '../models/cart_models.dart';
import 'api_values.dart';
import 'http_api_client.dart';
import 'http_repositories.dart';

/// One plate the server priced and checked against stock.
class BudgetSuggestion {
  BudgetSuggestion._(this.item, Map<String, dynamic> j)
    : total = ApiValues.integer(j['total'], 'total proposition'),
      remaining = ApiValues.integer(
        j['remaining'],
        'reste du budget',
        min: -2147483647,
      ),
      cartTotal = j['cartTotal'] as int?,
      recommended = j['recommended'] as bool;

  factory BudgetSuggestion.fromJson(Map<String, dynamic> j, String kitchenId) {
    final now = DateTime.now().toIso8601String();
    final item = CartItem.fromJson({
      ...j,
      'id': 'budget',
      'kitchenId': kitchenId,
      'imageAsset': '',
      'unitBasePrice': 0,
      'createdAt': now,
      'updatedAt': now,
    });
    final unitPrice = ApiValues.integer(j['unitPrice'], 'prix unitaire');
    return BudgetSuggestion._(
      CartItem.fromJson({
        ...item.toJson(),
        'unitBasePrice': unitPrice - item.modifiersTotal,
      }),
      j,
    );
  }

  /// The choices, in the format of a cart line.
  final CartItem item;

  /// What this request adds to the bill, and what is left of the budget
  /// (negative: what is missing).
  final int total, remaining;

  /// With the current cart; null when it is empty.
  final int? cartTotal;
  final bool recommended;
}

class BudgetResult {
  BudgetResult.fromJson(Map<String, dynamic> j)
    : deliveryFee = j['deliveryFee'] as int?,
      cartSubtotal = (j['cart'] as Map?)?['subtotal'] as int?,
      complete = j['complete'] as bool,
      suggestions = [
        for (final s in j['suggestions'] as List)
          BudgetSuggestion.fromJson(
            Map<String, dynamic>.from(s as Map),
            j['kitchenId'] as String,
          ),
      ],
      cheapest = j['cheapest'] == null
          ? null
          : BudgetSuggestion.fromJson(
              Map<String, dynamic>.from(j['cheapest'] as Map),
              j['kitchenId'] as String,
            );

  final int? deliveryFee, cartSubtotal;

  /// False: some plates were not tried, so an empty answer proves nothing.
  final bool complete;
  final List<BudgetSuggestion> suggestions;

  /// Best offer above the budget when nothing fits.
  final BudgetSuggestion? cheapest;
}

class BudgetRepository {
  const BudgetRepository(this._api);
  final HttpApiClient _api;

  /// Reads only: nothing is reserved and no cart is touched.
  Future<BudgetResult> suggest({
    required int budget,
    required int plates,
    required bool deliveryIncluded,
    required String kitchenId,
    String? zoneId,
    Set<String> locked = const {},
    Set<String> excludedAllergens = const {},
    List<CartItem> cart = const [],
  }) async => BudgetResult.fromJson(
    ApiValues.map(
      await _api.post(
        '/catalog/budget',
        body: {
          'budget': budget,
          'plates': plates,
          'deliveryIncluded': deliveryIncluded,
          'kitchenId': kitchenId,
          'zoneId': ?zoneId,
          if (locked.isNotEmpty) 'lockedOptionIds': locked.toList(),
          if (excludedAllergens.isNotEmpty)
            'excludedAllergens': excludedAllergens.toList(),
          if (cart.isNotEmpty) 'cart': cart.map(cartLineRequestJson).toList(),
        },
      ),
      'propositions',
    ),
  );
}
