import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/meal_draft.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/theme.dart';

/// Garde le plat dans le repas en cours d'écriture ; faux si le repas est plein.
bool addToMeal(BuildContext context, MealDraft meal, CartItem item) {
  final full = meal.dishes.length >= MealDraft.maxDishes;
  if (!full) meal.add(item);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          full
              ? 'Un repas compte ${MealDraft.maxDishes} plats différents au plus.'
              : '${item.productName} ajouté au repas',
        ),
      ),
    );
  return !full;
}

/// Le repas en cours d'écriture et le menu de la cuisine qui sert son adresse.
/// Il vit en mémoire : rien n'est envoyé avant « Enregistrer ».
class MealScope extends StatefulWidget {
  const MealScope({super.key, required this.uri, required this.child});
  final Uri uri;
  final Widget child;
  @override
  State<MealScope> createState() => _MealScopeState();
}

class _MealScopeState extends State<MealScope> {
  late final MealWeekController _week;
  late final CatalogController _menu;
  late final String? _series, _monday;
  late final List<CartItem> _handed;
  MealDraft? _draft;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _week = context.read<MealWeekController>();
    _menu = CatalogController(context.read<CatalogRepository>());
    _series = widget.uri.queryParameters['serie'];
    _monday = widget.uri.queryParameters['semaine'];
    _handed = _week.takeHanded();
    // Un écran de plats rechargé par le navigateur : le repas n'existait qu'en mémoire.
    if (widget.uri.path != AppRoutes.mealEdit) {
      _problem = 'Ses plats n’étaient pas encore enregistrés. Recommence depuis ta semaine.';
      return;
    }
    _week.addListener(_open);
    _open();
    if (_draft == null && !_week.loading) _read();
  }

  void _read() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _week.show(_monday ?? _week.week?.monday);
  });

  void _open() {
    final week = _week.week;
    if (_draft != null || _problem != null || week == null) return;
    if (_series == null) {
      _start(
        MealDraft(
          // Une semaine déjà commencée part d'aujourd'hui.
          date: week.monday.compareTo(week.today) > 0
              ? week.monday
              : week.today,
          addressId: context.read<SessionController>().selectedAddress?.id,
          dishes: _handed,
          handed: _handed.isNotEmpty,
        ),
      );
      return;
    }
    if (_monday != null && week.monday != _monday) return;
    final meal = week.meals
        .where((meal) => meal.scheduleId == _series)
        .firstOrNull;
    if (meal == null || meal.deleted || (!meal.open && !meal.recurring)) {
      _problem = 'Il a été supprimé, commandé ou son heure est passée.';
      if (_week.loading) _problem = null;
    } else {
      _start(
        MealDraft(
          meal: meal,
          date: meal.date,
          addressId: meal.addressId,
          dishes: meal.dishes,
        ),
      );
    }
    _redraw();
  }

  void _start(MealDraft draft) {
    _draft = draft..addListener(_loadMenu);
    _loadMenu();
    _redraw();
  }

  /// Le contrôleur peut prévenir pendant une construction.
  void _redraw() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) setState(() {});
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<SessionController>();
    _loadMenu();
  }

  /// La cuisine du repas dépend de son adresse, pas de celle du panier.
  void _loadMenu() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _draft == null) return;
    final session = context.read<SessionController>();
    final address = addressOf(session, _draft!);
    final zone = session.allZones
        .where((zone) => zone.id == address?.zoneId)
        .firstOrNull;
    _menu.setKitchen(zone?.kitchenId, available: zone?.kitchenId != null);
  });

  @override
  void dispose() {
    _week.removeListener(_open);
    _draft?.dispose();
    _menu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_draft case final draft?) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: draft),
          ChangeNotifierProvider.value(value: _menu),
        ],
        child: widget.child,
      );
    }
    final error = context.watch<MealWeekController>().error;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.mealWeek),
        title: const Text('Repas prévu'),
      ),
      body: _problem != null
          ? AppStateMessage(
              icon: Icons.event_busy_outlined,
              title: _series == null
                  ? 'Repas non enregistré'
                  : 'Ce repas ne se modifie plus',
              message: _problem!,
              actionLabel: 'Ma semaine',
              onAction: () => context.go(AppRoutes.mealWeek),
            )
          : error != null
          ? AppStateMessage(
              icon: Icons.wifi_off,
              title: 'Repas indisponible',
              message: error,
              actionLabel: 'Réessayer',
              onAction: () => _week.show(_monday),
            )
          : const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: CatalogSkeleton(itemCount: 3),
            ),
    );
  }
}

/// L'adresse du repas, si elle existe encore dans le compte.
Address? addressOf(SessionController session, MealDraft draft) => session
    .addresses
    .where((address) => address.id == draft.addressId)
    .firstOrNull;
