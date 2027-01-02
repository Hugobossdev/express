import 'catalog_models.dart';

/// Shared selection constraints for meal and cake configuration.
class ModifierChoices {
  ModifierChoices(
    this.groups, {
    Map<String, Set<String>>? initial,
    Map<String, int>? initialQuantities,
  }) {
    if (initial != null) {
      for (final entry in initial.entries) {
        selected[entry.key] = Set.of(entry.value);
      }
    }
    if (initialQuantities != null) quantities.addAll(initialQuantities);
  }
  final List<ModifierGroup> groups;
  final Map<String, Set<String>> selected = {};

  ModifierChoices copy() =>
      ModifierChoices(groups, initial: selected, initialQuantities: quantities);

  /// optionId -> units; absent = 1.
  final Map<String, int> quantities = {};
  int quantityOf(String optionId) => quantities[optionId] ?? 1;
  int unitsIn(String groupId) => (selected[groupId] ?? const <String>{}).fold(
    0,
    (n, id) => n + quantityOf(id),
  );

  /// A group shows when it has no condition or one of its trigger options
  /// is currently selected.
  bool visible(ModifierGroup g) =>
      g.visibleWhen.isEmpty || g.visibleWhen.any(all.contains);

  bool canIncrement(ModifierGroup g, ModifierOption o) {
    if (!contains(g.id, o.id)) return blockedReason(g, o) == null;
    return g.selection == ModifierSelection.multiple &&
        quantityOf(o.id) < o.maxQuantity &&
        unitsIn(g.id) < g.max;
  }

  /// Sets the units of [o] (0 removes it), clamped to its cap and the
  /// group's unit limit.
  void setQuantity(ModifierGroup g, ModifierOption o, int n) {
    if (n <= 0) {
      if (contains(g.id, o.id)) toggle(g, o);
      return;
    }
    if (!contains(g.id, o.id)) {
      toggle(g, o);
      if (!contains(g.id, o.id)) return;
    }
    if (g.selection == ModifierSelection.single) return;
    final room = g.max - (unitsIn(g.id) - quantityOf(o.id));
    final cap = o.maxQuantity < room ? o.maxQuantity : room;
    if (cap < 1) return; // restored cart already over the limit
    final q = n.clamp(1, cap);
    if (q == 1) {
      quantities.remove(o.id);
    } else {
      quantities[o.id] = q;
    }
  }

  /// Clears selections of groups that are no longer visible (repeats since
  /// clearing one group can hide another). Returns the emptied group ids.
  Set<String> pruneHidden() {
    final cleared = <String>{};
    var changed = true;
    while (changed) {
      changed = false;
      for (final g in groups) {
        if (visible(g) || inGroup(g.id).isEmpty) continue;
        for (final id in selected[g.id]!) {
          quantities.remove(id);
        }
        selected[g.id] = {};
        cleared.add(g.id);
        changed = true;
      }
    }
    return cleared;
  }

  Set<String> inGroup(String id) =>
      Set.unmodifiable(selected[id] ?? <String>{});
  bool contains(String group, String option) =>
      selected[group]?.contains(option) == true;
  Set<String> get all => selected.values.expand((ids) => ids).toSet();

  bool _conflicts(ModifierOption option, Set<String> others) =>
      _conflictWith(option, others) != null;

  /// First selected option (among [others]) that cannot be combined with
  /// [option], in either direction.
  ModifierOption? _conflictWith(ModifierOption option, Set<String> others) {
    for (final o in groups.expand((g) => g.options)) {
      if (!others.contains(o.id) || o.id == option.id) continue;
      if (option.incompatibleWith.contains(o.id) ||
          o.incompatibleWith.contains(option.id)) {
        return o;
      }
    }
    return null;
  }

  String? blockedReason(ModifierGroup group, ModifierOption option) {
    // Selected options must remain removable even after a catalog change.
    if (contains(group.id, option.id)) return null;
    if (!option.available) return option.note ?? 'Momentanément indisponible';
    final others = all;
    if (group.selection == ModifierSelection.single) {
      others.removeAll(inGroup(group.id));
    }
    final conflict = _conflictWith(option, others);
    if (conflict != null) {
      return option.note ?? 'Incompatible avec « ${conflict.label} »';
    }
    if (group.selection == ModifierSelection.multiple &&
        unitsIn(group.id) >= group.max) {
      return 'Limite de choix atteinte';
    }
    return null;
  }

  /// Why an already selected option (e.g. restored from the cart) can no
  /// longer be ordered; null when the choice is still valid.
  String? selectedIssue(ModifierGroup group, ModifierOption option) {
    if (!contains(group.id, option.id)) return null;
    if (!option.available) {
      return 'Plus disponible : retire ce choix';
    }
    final conflict = _conflictWith(option, all..remove(option.id));
    if (conflict != null) {
      return 'Incompatible avec « ${conflict.label} » : retire l’un des deux';
    }
    return null;
  }

  bool satisfied(ModifierGroup group) {
    final ids = inGroup(group.id);
    final units = unitsIn(group.id);
    if (units < group.min ||
        units > group.max ||
        (group.selection == ModifierSelection.single && ids.length > 1)) {
      return false;
    }
    for (final id in ids) {
      final option = group.options.where((o) => o.id == id).firstOrNull;
      if (option == null ||
          !option.available ||
          quantityOf(id) > option.maxQuantity ||
          _conflicts(option, all..remove(id))) {
        return false;
      }
    }
    return true;
  }

  bool get complete =>
      groups.where(visible).every(satisfied) &&
      groups.every((g) => visible(g) || inGroup(g.id).isEmpty) &&
      selected.keys.every((id) => groups.any((g) => g.id == id));

  /// Drops saved choices whose group or option no longer exists in the
  /// catalog (they could not be displayed, hence not removed). Returns the
  /// ids of the groups that lost a choice.
  Set<String> pruneUnknown() {
    final touched = <String>{};
    for (final id in selected.keys.toList()) {
      final group = groups.where((g) => g.id == id).firstOrNull;
      if (group == null) {
        selected.remove(id);
        continue;
      }
      final before = selected[id]!.length;
      selected[id]!.removeWhere((o) => !group.options.any((x) => x.id == o));
      quantities.removeWhere(
        (o, _) => !selected.values.any((s) => s.contains(o)),
      );
      if (selected[id]!.length != before) touched.add(id);
    }
    return touched;
  }

  /// Applies catalog defaults; with [only], restricted to those groups and
  /// only while they have no selection (keeps the customer's own choices).
  void applyDefaults({Set<String>? only}) {
    final targets = only == null
        ? groups
        : groups.where((g) => only.contains(g.id) && inGroup(g.id).isEmpty);
    _applyDefaults(targets.toList());
  }

  void _applyDefaults(List<ModifierGroup> targets) {
    // Each round handles the newly visible groups (explicit defaults before
    // the first-choice fallback); a pick can reveal more groups, so repeat.
    final done = <String>{};
    for (var round = 0; round <= targets.length; round++) {
      final batch = targets
          .where((g) => !done.contains(g.id) && visible(g))
          .toList();
      if (batch.isEmpty) return;
      done.addAll(batch.map((g) => g.id));
      for (final group in batch) {
        for (final option in group.options.where((o) => o.isDefault)) {
          if (option.available && blockedReason(group, option) == null) {
            selected.putIfAbsent(group.id, () => {}).add(option.id);
          }
        }
      }
      for (final group in batch) {
        if (group.selection != ModifierSelection.single ||
            group.min == 0 ||
            inGroup(group.id).isNotEmpty) {
          continue;
        }
        final option = group.options
            .where((o) => o.available && blockedReason(group, o) == null)
            .firstOrNull;
        if (option != null) selected[group.id] = {option.id};
      }
    }
  }

  void toggle(ModifierGroup group, ModifierOption option) {
    final ids = Set<String>.of(inGroup(group.id));
    if (ids.remove(option.id)) {
      selected[group.id] = ids;
      quantities.remove(option.id);
      return;
    }
    if (blockedReason(group, option) != null) return;
    if (group.selection == ModifierSelection.single) {
      ids.forEach(quantities.remove);
    }
    selected[group.id] = group.selection == ModifierSelection.single
        ? {option.id}
        : {...ids, option.id};
  }
}
