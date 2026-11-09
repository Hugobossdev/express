import 'catalog_models.dart';

/// Shared selection constraints for meal and cake configuration.
class ModifierChoices {
  ModifierChoices(this.groups, {Map<String, Set<String>>? initial}) {
    if (initial != null) {
      for (final entry in initial.entries) {
        selected[entry.key] = Set.of(entry.value);
      }
    }
  }
  final List<ModifierGroup> groups;
  final Map<String, Set<String>> selected = {};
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
        inGroup(group.id).length >= group.max) {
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
    if (ids.length < group.min ||
        ids.length > group.max ||
        (group.selection == ModifierSelection.single && ids.length > 1)) {
      return false;
    }
    for (final id in ids) {
      final option = group.options.where((o) => o.id == id).firstOrNull;
      if (option == null ||
          !option.available ||
          _conflicts(option, all..remove(id))) {
        return false;
      }
    }
    return true;
  }

  bool get complete =>
      groups.every(satisfied) &&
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

  void _applyDefaults(List<ModifierGroup> groups) {
    // Explicit catalog defaults precede legacy first-choice fallback.
    for (final group in groups) {
      for (final option in group.options.where((o) => o.isDefault)) {
        if (option.available && blockedReason(group, option) == null) {
          selected.putIfAbsent(group.id, () => {}).add(option.id);
        }
      }
    }
    for (final group in groups) {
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

  void toggle(ModifierGroup group, ModifierOption option) {
    final ids = Set<String>.of(inGroup(group.id));
    if (ids.remove(option.id)) {
      selected[group.id] = ids;
      return;
    }
    if (blockedReason(group, option) != null) return;
    selected[group.id] = group.selection == ModifierSelection.single
        ? {option.id}
        : {...ids, option.id};
  }
}
