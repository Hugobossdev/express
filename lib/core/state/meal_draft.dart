import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/cart_models.dart';
import '../models/meal_week.dart';
import '../repositories/meals_repository.dart';

/// Un repas en cours d'écriture. Le panier personnel n'est ni lu ni modifié.
class MealDraft extends ChangeNotifier {
  MealDraft({
    this.meal,
    required this.date,
    this.addressId,
    List<CartItem> dishes = const [],
    this.handed = false,
  }) : dishes = [...dishes],
       time = meal?.time,
       endsOn = meal?.endsOn,
       weekly = false,
       // Un ancien planning sans adresse se complète une fois pour toutes.
       everyWeek =
           meal != null &&
           (!meal.recurring || !meal.open || meal.addressId == null);

  static const maxDishes = 10;

  /// Commencé depuis une composition ou une commande passée.
  final bool handed;

  /// Nul : un nouveau repas.
  final PlannedMeal? meal;
  List<CartItem> dishes;
  String date;
  String? time, addressId, endsOn;

  /// Nouveau repas : chaque semaine le même jour.
  bool weekly;

  /// Repas existant : toutes les semaines, ou seulement celle-ci.
  bool everyWeek;

  void edit(VoidCallback change) {
    change();
    notifyListeners();
  }

  void add(CartItem dish) => edit(() => dishes = [...dishes, dish]);

  /// Un même plat garde son identifiant de ligne quand ses choix changent.
  void replace(String id, CartItem dish) =>
      edit(() => dishes = [for (final d in dishes) d.id == id ? dish : d]);

  void remove(CartItem dish) => edit(
    () => dishes = [
      for (final d in dishes)
        if (d.id != dish.id) d,
    ],
  );

  static String _lines(List<CartItem> dishes) =>
      jsonEncode([for (final dish in dishes) mealLine(dish)]);

  /// Ce qui diffère du repas affiché ; tout, pour un nouveau repas.
  MealChanges get changes {
    final before = meal;
    return MealChanges(
      date: date == before?.date ? null : date,
      time: time == before?.time ? null : time,
      addressId: addressId == before?.addressId ? null : addressId,
      dishes: before != null && _lines(dishes) == _lines(before.dishes)
          ? null
          : dishes,
    );
  }
}
