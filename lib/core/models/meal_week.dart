import 'cart_models.dart';

enum MealState {
  planned('PLANNED', 'Prévu'),
  toConfirm('TO_CONFIRM', 'À confirmer'),
  ordered('ORDERED', 'Commandé'),
  skipped('SKIPPED', 'Sauté'),
  suspended('SUSPENDED', 'Suspendu'),
  past('PAST', 'Passé'),

  /// État ajouté par un serveur plus récent : on montre le repas, sans action.
  unknown('', 'État non reconnu');

  const MealState(this.code, this.label);
  final String code, label;
}

/// Un plat d'un repas, avec le nom et le prix que le serveur lui donne aujourd'hui.
class MealDish {
  MealDish.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      imageAsset = j['imageAsset'] as String,
      details = j['details'] as String,
      quantity = j['quantity'] as int;
  final String name, imageAsset, details;
  final int quantity;
}

class MealEstimate {
  MealEstimate.fromJson(Map<String, dynamic> j)
    : total = j['total'] as int,
      covered = j['covered'] as int;
  final int total, covered;
}

/// Un repas d'une semaine : une série ou un repas unique, avec ce qui a changé cette semaine-là.
class PlannedMeal {
  PlannedMeal._(Map<String, dynamic> j, this.items)
    : scheduleId = j['scheduleId'] as String,
      monday = j['monday'] as String,
      version = j['version'] as int,
      weekVersion = j['weekVersion'] as int,
      name = j['name'] as String,
      recurring = j['recurring'] as bool,
      deleted = j['deleted'] as bool,
      endsOn = j['endsOn'] as String?,
      changed = j['changed'] as bool,
      date = j['date'] as String,
      time = j['time'] as String,
      slotLabel = j['slotLabel'] as String,
      addressId = (j['address'] as Map?)?['id'] as String?,
      addressLabel = (j['address'] as Map?)?['label'] as String?,
      state =
          MealState.values.where((s) => s.code == j['state']).firstOrNull ??
          MealState.unknown,
      reason = (j['reason'] as Map?)?['message'] as String?,
      estimate = j['estimate'] == null
          ? null
          : MealEstimate.fromJson(
              Map<String, dynamic>.from(j['estimate'] as Map),
            ),
      orderable = j['orderable'] as bool,
      automation = j['automation'] as String,
      automatic = j['automatic'] as bool,
      orderId = (j['order'] as Map?)?['id'] as String?,
      dishes = [
        for (final (i, raw) in (j['lines'] as List).indexed)
          CartItem.fromJson({
            'productName': items[i].name,
            'imageAsset': items[i].imageAsset,
            'unitBasePrice': 0,
            ...Map<String, dynamic>.from(raw as Map),
            'id': 'plat-$i',
            // Le planning ne date pas ses plats ; personne ne lit ces deux champs ici.
            'createdAt': '1970-01-01T00:00:00.000Z',
            'updatedAt': '1970-01-01T00:00:00.000Z',
          }),
      ];

  factory PlannedMeal.fromJson(Map<String, dynamic> j) => PlannedMeal._(j, [
    for (final item in j['items'] as List)
      MealDish.fromJson(Map<String, dynamic>.from(item as Map)),
  ]);

  final String scheduleId, monday, name, date, time, slotLabel, automation;
  final int version, weekVersion;
  final bool recurring, deleted, changed, orderable, automatic;
  final String? endsOn, addressId, addressLabel, reason, orderId;
  final MealState state;
  final MealEstimate? estimate;
  final List<MealDish> items;

  /// Les mêmes plats, au format du panier, pour les modifier.
  final List<CartItem> dishes;

  /// Cette semaine-là peut encore changer.
  bool get open =>
      state == MealState.planned ||
      state == MealState.toConfirm ||
      state == MealState.skipped;
}

class MealWeek {
  MealWeek.fromJson(Map<String, dynamic> j)
    : enabled = j['enabled'] as bool,
      automationEnabled = j['automationEnabled'] as bool,
      monday = j['monday'] as String,
      previous = j['previous'] as String?,
      next = j['next'] as String?,
      today = j['today'] as String,
      lastDate = j['lastDate'] as String,
      meals = [
        for (final meal in j['meals'] as List)
          PlannedMeal.fromJson(Map<String, dynamic>.from(meal as Map)),
      ],
      estimate = MealEstimate.fromJson(
        Map<String, dynamic>.from(j['estimate'] as Map),
      );

  final bool enabled, automationEnabled;

  /// Dates seules, au fuseau de la cuisine. Nul : pas de semaine plus loin.
  final String monday, today, lastDate;
  final String? previous, next;
  final List<PlannedMeal> meals;
  final MealEstimate estimate;
}

enum CopyResult {
  added('ADDED', 'À ajouter'),
  identical('IDENTICAL', 'Déjà prévu'),
  past('PAST', 'Heure passée'),
  closed('CLOSED', 'Cuisine fermée à cette heure'),
  incomplete('INCOMPLETE', 'À compléter avant de copier');

  const CopyResult(this.code, this.label);
  final String code, label;
}

class CopiedMeal {
  CopiedMeal.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      date = j['date'] as String,
      time = j['time'] as String,
      result = CopyResult.values.firstWhere((r) => r.code == j['result']);
  final String name, date, time;
  final CopyResult result;
}
