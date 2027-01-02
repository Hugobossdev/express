import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/cart_models.dart';
import '../models/meal_week.dart';
import '../repositories/compositions_repository.dart';
import '../repositories/meals_repository.dart';
import '../validation/user_error_message.dart';

/// La semaine affichée. Le serveur décide des états, des prix et de ce qui est permis.
class MealWeekController extends ChangeNotifier {
  MealWeekController(this.repository) {
    unawaited(show());
  }
  final MealsRepository repository;

  /// Gardée à l'écran si la lecture suivante échoue.
  MealWeek? week;
  String? error;
  bool loading = false, busy = false;
  bool _offline = false, _disposed = false;
  String? _asked;
  int _reads = 0;

  /// Plats confiés à l'écran d'ajout, depuis une composition ou une commande passée.
  List<CartItem> handed = const [];
  List<CartItem> takeHanded() {
    final dishes = handed;
    handed = const [];
    return dishes;
  }

  bool get enabled => week?.enabled ?? false;

  /// Option fermée : rien à proposer. Jamais lue faute de réseau : l'écran le dit.
  bool get visible => enabled || (week == null && _offline);

  Future<void> retry() => show(_asked);

  /// La dernière semaine demandée gagne, même si une réponse plus ancienne arrive après.
  Future<void> show([String? day]) async {
    if (_disposed || !repository.signedIn) return;
    final read = ++_reads;
    _asked = day;
    loading = true;
    notifyListeners();
    try {
      final next = await repository.week(day);
      if (_disposed || read != _reads) return;
      week = next;
      _asked = next.monday;
      error = null;
    } catch (failure) {
      if (_disposed || read != _reads) return;
      error = userErrorMessage(failure);
      _offline = unconfirmed(failure);
    }
    loading = false;
    notifyListeners();
  }

  /// Une écriture à la fois, puis la semaine est relue : réussie, refusée ou sans réponse.
  Future<T> _write<T>(
    Future<T> Function() send, {
    String? Function(T)? open,
  }) async {
    if (busy) throw StateError('Une modification est déjà en cours.');
    busy = true;
    notifyListeners();
    var day = _asked;
    try {
      final result = await send();
      day = open?.call(result) ?? day;
      return result;
    } finally {
      busy = false;
      if (!_disposed) unawaited(show(day));
    }
  }

  /// La semaine du nouveau repas s'affiche.
  Future<void> create(
    MealChanges content, {
    String? name,
    required bool weekly,
    String? endsOn,
  }) => _write<PlannedMeal>(
    () =>
        repository.create(content, name: name, weekly: weekly, endsOn: endsOn),
    open: (meal) => meal.monday,
  );

  Future<void> update(
    PlannedMeal meal,
    MealChanges changes, {
    String? name,
    bool? enabled,
    ({String? date})? endsOn,
  }) => _write(
    () => repository.update(
      meal,
      changes,
      name: name,
      enabled: enabled,
      endsOn: endsOn,
    ),
  );

  Future<void> setWeek(
    PlannedMeal meal, {
    MealChanges changes = const MealChanges(),
    bool? skipped,
  }) => _write(
    () => repository.setWeek(meal, changes: changes, skipped: skipped),
  );

  Future<List<CopiedMeal>> copy({
    required bool wholeWeek,
    required String from,
    required String to,
  }) => _write(
    () => repository.copy(
      wholeWeek: wholeWeek,
      from: from,
      to: to,
      preview: false,
    ),
    open: (_) => to,
  );

  Future<void> remove(PlannedMeal meal) =>
      _write(() => repository.remove(meal));

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
