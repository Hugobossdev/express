import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';

/// A single step of the Food Builder: one or more modifier groups presented
/// together. Steps are derived from the `step` index of each ModifierGroup.
@immutable
class BuilderStep {
  final int index;
  final String title;
  final List<ModifierGroup> groups;
  const BuilderStep({
    required this.index,
    required this.title,
    required this.groups,
  });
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
  String cakeMessage = '';
  void setCakeMessage(String value) {
    cakeMessage = value;
    notifyListeners();
  }

  List<String> get cakeErrors {
    final policy = product.cakePolicy;
    if (policy == null) return const [];
    final selected = allSelectedOptionIds;
    return [
      if (selected.contains(policy.messageOptionId) !=
          cakeMessage.trim().isNotEmpty)
        'Pour un message personnalisé, sélectionne son option et saisis le texte.',
      if (cakeMessage.trim().length > policy.messageMaxLength)
        'Message limité à ${policy.messageMaxLength} caractères.',
      if (composedNote.length > policy.notesMaxLength)
        'Instructions limitées à ${policy.notesMaxLength} caractères.',
      if (policy.quoteSizeOptionIds.any(selected.contains) ||
          selectedModifiers
                  .where((m) => m.groupId == policy.decorationGroupId)
                  .length >=
              policy.quoteDecorationCount)
        'Cette composition nécessite un devis manuel, indisponible dans ce parcours. Choisis une autre taille ou moins de décorations.',
    ];
  }

  bool submitting = false;
  bool _disposed = false;

  /// Keep the validated snapshot and its owner together across network waits.
  Future<bool> submit(
    CartController cart,
    PricingRepository pricing, {
    required bool validateOnServer,
  }) async {
    if (submitting || _disposed || !isComplete) return false;
    final epoch = cart.accountEpoch;
    final item = buildCartItem();
    submitting = true;
    notifyListeners();
    try {
      if (validateOnServer) await pricing.validateCustomization(item);
      if (_disposed) return false;
      cart.checkAccount(epoch);
      await cart.addItem(item);
      if (_disposed) return false;
      cart.checkAccount(epoch);
      return true;
    } finally {
      submitting = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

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
    'Épicé',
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
      result.add(
        BuilderStep(
          index: i,
          title: groups.length == 1 ? groups.first.title : 'Personnalisation',
          groups: groups,
        ),
      );
    }
    // Final recap / preferences step.
    result.add(
      BuilderStep(
        index: result.length,
        title: 'Préférences et récapitulatif',
        groups: const [],
      ),
    );
    return result;
  }

  int get totalSteps => steps.length;
  bool get isLastStep => _stepIndex >= totalSteps - 1;
  List<String> get stepLabels => steps.map((s) => s.title).toList();

  Set<String> selectedIn(String groupId) =>
      Set.unmodifiable(_selection[groupId] ?? <String>{});
  bool isSelected(String groupId, String optionId) =>
      selectedIn(groupId).contains(optionId);

  /// Every option id currently selected, across all groups.
  Set<String> get allSelectedOptionIds =>
      _selection.values.expand((e) => e).toSet();

  // ------------------------------------------------------------------- rules

  bool _conflicts(ModifierOption option, Set<String> selected) {
    if (option.incompatibleWith.any(selected.contains)) return true;
    for (final group in product.modifierGroups) {
      for (final other in group.options) {
        if (selected.contains(other.id) &&
            other.incompatibleWith.contains(option.id)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Check the resulting selection, excluding the radio choice being replaced.
  bool isBlocked(ModifierGroup group, ModifierOption option) {
    if (!product.modifierGroups.contains(group) ||
        !group.options.contains(option))
      return true;
    // Removing a selected option must remain possible.
    if (isSelected(group.id, option.id)) return false;
    if (!option.available || group.max == 0) return true;
    final selected = <String>{
      for (final entry in _selection.entries)
        if (group.selection != ModifierSelection.single ||
            entry.key != group.id)
          ...entry.value,
      option.id,
    };
    return _conflicts(option, selected);
  }

  String? blockedReason(ModifierGroup group, ModifierOption option) {
    if (!isBlocked(group, option)) return null;
    if (!option.available) return option.note ?? 'Momentanément indisponible';
    if (group.max == 0) return 'Aucun choix autorisé dans ce groupe';
    return option.note ?? 'Incompatible avec tes choix actuels';
  }

  bool groupSatisfied(ModifierGroup group) {
    final selected = selectedIn(group.id);
    if (selected.length < group.min ||
        selected.length > group.max ||
        (group.selection == ModifierSelection.single && selected.length > 1)) {
      return false;
    }
    return selected.every((id) {
      final options = group.options.where((option) => option.id == id);
      return options.length == 1 &&
          options.single.available &&
          !_conflicts(options.single, allSelectedOptionIds);
    });
  }

  bool stepSatisfied(int index) {
    final list = steps;
    if (index >= list.length) return true;
    return list[index].groups.every(groupSatisfied);
  }

  bool get canContinue => stepSatisfied(_stepIndex);
  bool get isComplete =>
      product.available &&
      product.modifierGroups.every(groupSatisfied) &&
      dependencyErrors.isEmpty &&
      cakeErrors.isEmpty;

  List<String> missingDependencies(ModifierOption option) => option
      .requiresOptionIds
      .where((id) => !allSelectedOptionIds.contains(id))
      .toList();

  String dependencyHint(ModifierOption option) {
    final labels = {
      for (final group in product.modifierGroups)
        for (final other in group.options) other.id: other.label,
    };
    return 'Nécessite : ${option.requiresOptionIds.map((id) => labels[id] ?? id).join(', ')}';
  }

  List<String> get dependencyErrors => [
    for (final group in product.modifierGroups)
      for (final option in group.options)
        if (isSelected(group.id, option.id) &&
            missingDependencies(option).isNotEmpty)
          '${option.label} — ${dependencyHint(option)}',
  ];

  List<String> get missingRequirements => [
    ...product.modifierGroups
        .where((g) => !groupSatisfied(g))
        .map(
          (g) => g.min == g.max
              ? '${g.title} : ${g.min} choix requis'
              : '${g.title} : entre ${g.min} et ${g.max} choix',
        ),
    ...dependencyErrors,
    ...cakeErrors,
  ];

  // ----------------------------------------------------------------- actions

  void _applyDefaults() {
    for (final g in product.modifierGroups) {
      if (g.selection == ModifierSelection.single && g.min > 0) {
        final first = g.options.where((o) => !isBlocked(g, o)).toList();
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
    notifyListeners();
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
          result.add(
            SelectedModifier(
              groupId: g.id,
              groupTitle: g.title,
              optionId: o.id,
              optionLabel: o.label,
              priceDelta: o.priceDelta,
            ),
          );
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
      requiresSchedule: product.cakePolicy != null,
      cakeMessage: product.cakePolicy != null && cakeMessage.trim().isNotEmpty
          ? cakeMessage.trim()
          : null,
      allergens: allergens,
    );
  }
}
