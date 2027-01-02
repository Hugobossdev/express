import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/nav.dart';

bool canAddToWeek(BuildContext context) =>
    context.watch<MealWeekController?>()?.enabled ?? false;

/// Ouvre un nouveau repas déjà rempli ; rien n'est enregistré avant la fin.
void addToWeek(BuildContext context, List<CartItem> dishes) {
  context.read<MealWeekController>().handed = dishes;
  context.push(AppRoutes.mealEdit);
}
