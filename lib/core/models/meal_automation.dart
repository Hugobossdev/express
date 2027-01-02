import 'meal_week.dart';

/// Tout ce que le client lit avant d'accepter qu'une série se commande seule.
class MealAutomation {
  MealAutomation.fromJson(Map<String, dynamic> j)
    : scheduleId = j['scheduleId'] as String,
      version = j['version'] as int,
      enabled = j['enabled'] as bool,
      state = j['state'] as String,
      stopped = j['stopped'] as String?,
      consentAt = _date(j['consentAt']),
      reason = (j['reason'] as Map?)?['message'] as String?,
      dayOfWeek = j['dayOfWeek'] as int,
      time = j['time'] as String,
      endsOn = j['endsOn'] as String?,
      address = (j['address'] as Map?)?['label'] as String?,
      firstAt = _date(j['firstAt']),
      hoursBefore = j['hoursBefore'] as int,
      dishes = [
        for (final item in j['items'] as List)
          MealDish.fromJson({
            'imageAsset': '',
            ...Map<String, dynamic>.from(item as Map),
          }),
      ],
      mealsPerOrder = j['mealsPerOrder'] as int?,
      maxTotal = j['maxTotal'] as int,
      formula = (j['formula'] as Map?)?['name'] as String?,
      formulaEndsAt = _date((j['formula'] as Map?)?['endsAt']);

  final String scheduleId, state, time;
  final int version, dayOfWeek, hoursBefore, maxTotal;
  final bool enabled;

  /// [reason] : pourquoi l'accord n'est pas possible. [stopped] : ce qui a arrêté le précédent.
  final String? stopped, reason, endsOn, address, formula;
  final DateTime? consentAt, firstAt, formulaEndsAt;
  final List<MealDish> dishes;
  final int? mealsPerOrder;

  bool get on => state == 'ON';

  /// Un accord existe, même suspendu par une modification de la série.
  bool get agreed => on || state == 'TO_CONFIRM';

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.parse(value as String);
}
