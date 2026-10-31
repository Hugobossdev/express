import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';

/// A single step of the Food Builder: one or more modifier groups presented
/// together. Steps are derived from the `step` index of each ModifierGroup.
@immutable
class BuilderStep {
  final int index;
  final String title;
  final List<ModifierGroup> groups;
  const BuilderStep(
      {required this.index, required this.title, required this.groups});
}

/// Drives the multi-step meal configurator.
///
/// Rules enforced:
/// - min/max selections per group (single => radio behaviour)
/// - unavailable options cannot be picked
/// - incompatibilities (both directions) disable conflicting options
/// - price recomputed on every change (demo only; backend stays authoritative)
class FoodBuilderController extends ChangeNotifier {
  FoodBuilderController(this.product) {
    _applyDefaults();
  }

  final Product product;

  final Map<String, Set<String>> _selection = {};
  int _stepIndex = 0;
  int _quantity = 1;
  String _instructions = '';
  String _spiceLevel = 'Normal';
  final Set<String> _preferences = <String>{};

  static const List<String> spiceLevels = [
    'Sans piment',
    'Doux',
    'Normal',
    'Épicé'
  ];
  static const List<String> preferenceTags = [
    'Sans oignon',
    'Peu de sel',
    'Bien cuit',
    'Sauce à part',
    'Emballage séparé',
  ];

  // ----------------------------------------------------------------- getters

  int get stepIndex => _stepIndex;
  int get quantity => _quantity;
  String get instructions => _instructions;
  String get spiceLevel => _spiceLevel;
  Set<String> get preferences => Set.unmodifiable(_preferences);

  List<BuilderStep> get steps {
    final byStep = <int, List<ModifierGroup>>{};
    for (final g in product.modifierGroups) {
      byStep.putIfAbsent(g.step, () => []).add(g);
    }
    final keys = byStep.keys.toList()..sort();
    final result = <BuilderStep>[];
    for (var i = 0; i < keys.length; i++) {
      final groups = byStep[keys[i]]!;
      result.add(BuilderStep(
        index: i,
        title: groups.length == 1 ? groups.first.title : 'Personnalisation',
        groups: groups,
      ));
    }
    // Final recap / preferences step.
    result.add(BuilderStep(
        index: result.length,
        title: 'Préférences et récapitulatif',
        groups: const []));
    return result;
  }

  int get totalSteps => steps.length;
  bool get isLastStep => _stepIndex >= totalSteps - 1;
  List<String> get stepLabels => steps.map((s) => s.title).toList();

  Set<String> selectedIn(String groupId) => _selection[groupId] ?? <String>{};
  bool isSelected(String groupId, String optionId) =>
      selectedIn(groupId).contains(optionId);

  /// Every option id currently selected, across all groups.
  Set<String> get allSelectedOptionIds =>
      _selection.values.expand((e) => e).toSet();

  // ------------------------------------------------------------------- rules

  /// Options incompatible with the current selection are blocked.
  bool isBlocked(ModifierGroup group, ModifierOption option) {
    if (!option.available) return true;
    final selected = allSelectedOptionIds;
    // Direct incompatibility declared on the option itself.
    if (option.incompatibleWith.any(selected.contains)) return true;
    // Reverse incompatibility declared on an already-selected option.
    for (final g in product.modifierGroups) {
      for (final o in g.options) {
        if (selected.contains(o.id) && o.incompatibleWith.contains(option.id)) {
          return true;
        }
      }
    }
    return false;
  }

  String? blockedReason(ModifierGroup group, ModifierOption option) {
    if (!option.available) return option.note ?? 'Momentanément indisponible';
    if (isBlocked(group, option)) {
      return option.note ?? 'Incompatible avec tes choix actuels';
    }
    return null;
  }

  bool groupSatisfied(ModifierGroup group) {
    final n = selectedIn(group.id).length;
    return n >= group.min && n <= group.max;
  }

  bool stepSatisfied(int index) {
    final list = steps;
    if (index >= list.length) return true;
    return list[index].groups.every(groupSatisfied);
  }

  bool get canContinue => stepSatisfied(_stepIndex);
  bool get isComplete => product.modifierGroups.every(groupSatisfied);

  List<String> get missingRequirements => product.modifierGroups
      .where((g) => !groupSatisfied(g))
      .map((g) => g.min == g.max
          ? '${g.title} : ${g.min} choix requis'
          : '${g.title} : entre ${g.min} et ${g.max} choix')
      .toList();

  // ----------------------------------------------------------------- actions

  void _applyDefaults() {
    for (final g in product.modifierGroups) {
      if (g.selection == ModifierSelection.single && g.min > 0) {
        final first = g.options.where((o) => o.available).toList();
        if (first.isNotEmpty) _selection[g.id] = {first.first.id};
      }
    }
  }

  void toggle(ModifierGroup group, ModifierOption option) {
    if (isBlocked(group, option)) return;
    final current = Set<String>.from(selectedIn(group.id));
    if (group.selection == ModifierSelection.single) {
      if (current.contains(option.id) && group.min == 0) {
        current.clear();
      } else {
        current
          ..clear()
          ..add(option.id);
      }
    } else {
      if (current.contains(option.id)) {
        current.remove(option.id);
      } else {
        if (current.length >= group.max) return;
        current.add(option.id);
      }
    }
    _selection[group.id] = current;
    _pruneIncompatible();
    notifyListeners();
  }

  /// Drop selections that became incompatible after the last change.
  void _pruneIncompatible() {
    var changed = true;
    while (changed) {
      changed = false;
      for (final g in product.modifierGroups) {
        final selected = Set<String>.from(selectedIn(g.id));
        for (final id in selected) {
          final option = g.options.where((o) => o.id == id).toList();
          if (option.isEmpty) continue;
          final others = allSelectedOptionIds..remove(id);
          final conflicts = option.first.incompatibleWith.any(others.contains);
          if (conflicts) {
            final updated = Set<String>.from(selectedIn(g.id))..remove(id);
            _selection[g.id] = updated;
            changed = true;
            break;
          }
        }
        if (changed) break;
      }
    }
  }

  void setQuantity(int value) {
    _quantity = value.clamp(1, 20);
    notifyListeners();
  }

  void setInstructions(String value) {
    _instructions = value;
  }

  void setSpiceLevel(String value) {
    _spiceLevel = value;
    notifyListeners();
  }

  void togglePreference(String tag) {
    if (!_preferences.remove(tag)) _preferences.add(tag);
    notifyListeners();
  }

  void goTo(int index) {
    _stepIndex = index.clamp(0, totalSteps - 1);
    notifyListeners();
  }

  void next() {
    if (!canContinue) return;
    goTo(_stepIndex + 1);
  }

  void back() => goTo(_stepIndex - 1);

  // ------------------------------------------------------------------ pricing

  List<SelectedModifier> get selectedModifiers {
    final result = <SelectedModifier>[];
    for (final g in product.modifierGroups) {
      for (final o in g.options) {
        if (isSelected(g.id, o.id)) {
          result.add(SelectedModifier(
            groupId: g.id,
            groupTitle: g.title,
            optionId: o.id,
            optionLabel: o.label,
            priceDelta: o.priceDelta,
          ));
        }
      }
    }
    return result;
  }

  int get modifiersTotal =>
      selectedModifiers.fold(0, (s, m) => s + m.priceDelta);
  int get unitPrice => product.basePrice + modifiersTotal;
  int get totalPrice => unitPrice * _quantity;

  /// Allergens of the product plus those carried by selected options.
  List<String> get allergens {
    final set = <String>{...product.allergens};
    for (final g in product.modifierGroups) {
      for (final o in g.options) {
        if (isSelected(g.id, o.id)) set.addAll(o.allergens);
      }
    }
    return set.toList();
  }

  String get composedNote {
    final parts = <String>[];
    if (_spiceLevel != 'Normal') parts.add('Piment : $_spiceLevel');
    if (_preferences.isNotEmpty) parts.add(_preferences.join(', '));
    if (_instructions.trim().isNotEmpty) parts.add(_instructions.trim());
    return parts.join(' · ');
  }

  CartItem buildCartItem() {
    final note = composedNote;
    final item = CartItem.fromBuilder(
      id: 'ci_${DateTime.now().microsecondsSinceEpoch}',
      product: product,
      variant: null,
      modifiers: selectedModifiers,
      quantity: _quantity,
      note: note.isEmpty ? null : note,
    );
    return CartItem(
      id: item.id,
      productId: item.productId,
      productName: item.productName,
      imageAsset: item.imageAsset,
      unitBasePrice: item.unitBasePrice,
      quantity: item.quantity,
      createdAt: item.createdAt,
      updatedAt: item.updatedAt,
      modifiers: item.modifiers,
      note: item.note,
      allergens: allergens,
    );
  }
}
