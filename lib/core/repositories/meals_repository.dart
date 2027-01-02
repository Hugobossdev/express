import '../models/cart_models.dart';
import '../models/meal_automation.dart';
import '../models/meal_week.dart';
import 'compositions_repository.dart';
import 'http_api_client.dart';
import 'http_repositories.dart';

/// Ce qui change dans un repas ; un champ nul reste tel quel.
class MealChanges {
  const MealChanges({this.date, this.time, this.addressId, this.dishes});
  final String? date, time, addressId;
  final List<CartItem>? dishes;

  bool get isEmpty =>
      date == null && time == null && addressId == null && dishes == null;

  Map<String, dynamic> toJson() => {
    'date': ?date,
    'time': ?time,
    'addressId': ?addressId,
    if (dishes != null) 'items': [for (final dish in dishes!) mealLine(dish)],
  };
}

Map<String, dynamic> mealLine(CartItem item) =>
    cartLineRequestJson(item)..remove('id');

class MealsRepository {
  MealsRepository(this._api) : _writes = RetriedWrites(_api);
  final HttpApiClient _api;
  final RetriedWrites _writes;

  bool get signedIn => _api.accessToken != null;

  /// [day] : un jour de la semaine voulue ; absent, cette semaine.
  Future<MealWeek> week([String? day]) async => MealWeek.fromJson(
    _map(
      await _api.get(
        '/schedules/week${day == null ? '' : '?start=$day'}',
        authenticated: true,
      ),
    ),
  );

  /// Les débuts de plage possibles ce jour-là, à l'heure de la cuisine.
  Future<List<String>> times(String addressId, String date) async =>
      (_map(
                await _api.get(
                  '/schedules/times?addressId=$addressId&date=$date',
                  authenticated: true,
                ),
              )['times']
              as List)
          .cast<String>();

  Future<PlannedMeal> create(
    MealChanges content, {
    String? name,
    required bool weekly,
    String? endsOn,
  }) async => PlannedMeal.fromJson(
    _map(
      await _writes.send('POST', '/schedules', {
        'name': ?name,
        ...content.toJson(),
        'weekly': weekly,
        'endsOn': ?endsOn,
      }),
    ),
  );

  /// Toutes les semaines d'une série, ou un repas unique.
  Future<void> update(
    PlannedMeal meal,
    MealChanges changes, {
    String? name,
    bool? enabled,
    ({String? date})? endsOn,
  }) {
    final body = changes.toJson();
    final date = body.remove('date') as String?;
    return _writes.send('PATCH', '/schedules/${meal.scheduleId}', {
      'version': meal.version,
      'name': ?name,
      'enabled': ?enabled,
      ...body,
      if (date != null && meal.recurring)
        'dayOfWeek': DateTime.parse('${date}T00:00:00Z').weekday
      else
        'date': ?date,
      if (endsOn != null) 'endsOn': endsOn.date,
    });
  }

  /// Cette semaine seulement.
  Future<void> setWeek(
    PlannedMeal meal, {
    MealChanges changes = const MealChanges(),
    bool? skipped,
  }) => _writes.send(
    'PUT',
    '/schedules/${meal.scheduleId}/weeks/${meal.monday}',
    {'weekVersion': meal.weekVersion, 'skipped': ?skipped, ...changes.toJson()},
  );

  Future<List<CopiedMeal>> copy({
    required bool wholeWeek,
    required String from,
    required String to,
    required bool preview,
  }) async {
    final body = {
      'from': from,
      'to': to,
      'scope': wholeWeek ? 'WEEK' : 'DAY',
      'preview': preview,
    };
    final data = _map(await _writes.send('POST', '/schedules/copy', body));
    return [
      for (final item in data['items'] as List) CopiedMeal.fromJson(_map(item)),
    ];
  }

  /// Le devis ordinaire de ce repas : ses plats, son adresse et sa plage, sans le panier.
  Future<PriceQuote> quote(
    PlannedMeal meal, {
    String? couponCode,
    int? includedMeals,
  }) async {
    final data = _map(
      await _api.post(
        '/schedules/${meal.scheduleId}/weeks/${meal.monday}/quote',
        authenticated: true,
        idempotencyKey: HttpApiClient.newIdempotencyKey(),
        body: {
          'couponCode': ?couponCode,
          'includedMeals': includedMeals ?? 'auto',
        },
      ),
    );
    final read = _map(_map(data['snapshot'])['meal']);
    if (read['version'] != meal.version ||
        read['weekVersion'] != meal.weekVersion) {
      throw const ApiException(
        'Ce repas a changé. Reviens à ta semaine pour le relire.',
        statusCode: 409,
        code: 'MEAL_CHANGED',
      );
    }
    return HttpPricingRepository.quoteFromJson(data);
  }

  Future<MealAutomation> automation(String scheduleId) async =>
      MealAutomation.fromJson(
        _map(
          await _api.get(
            '/schedules/$scheduleId/automation',
            authenticated: true,
          ),
        ),
      );

  /// L'accord porte sur ce qui vient d'être lu.
  Future<void> allow(MealAutomation read) => _writes.send(
    'POST',
    '/schedules/${read.scheduleId}/automation',
    {'version': read.version, 'accept': true},
  );

  Future<void> revoke(String scheduleId) =>
      _writes.send('DELETE', '/schedules/$scheduleId/automation');

  Future<void> remove(PlannedMeal meal) async {
    try {
      await _api.delete('/schedules/${meal.scheduleId}');
    } on ApiException catch (error) {
      // Déjà supprimé, ici ou sur un autre appareil.
      if (error.statusCode != 404) rethrow;
    }
  }

  Map<String, dynamic> _map(Object? row) =>
      Map<String, dynamic>.from(row as Map);
}
