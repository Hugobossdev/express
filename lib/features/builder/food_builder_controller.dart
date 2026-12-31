import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';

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
/// - price recomputed on every change (indicative only; backend stays authoritative)
class FoodBuilderController extends ChangeNotifier {
  FoodBuilderController(
    this.product, {
    String? variantId,
    CartItem? initialItem,
    CartItem? savedItem,
  }) : assert(initialItem == null || savedItem == null),
       original = initialItem,
       _source = initialItem ?? savedItem {
    _choices = ModifierChoices(product.modifierGroups);
    final source = _source;
    if (source != null) {
      for (final modifier in source.modifiers) {
        final known = product.modifierGroups.any(
          (g) =>
              g.id == modifier.groupId &&
              g.options.any((o) => o.id == modifier.optionId),
        );
        if (!known) {
          _droppedChoices.add(modifier.optionLabel);
          continue;
        }
        _choices.selected
            .putIfAbsent(modifier.groupId, () => {})
            .add(modifier.optionId);
        if (modifier.quantity > 1) {
          _choices.quantities[modifier.optionId] = modifier.quantity;
        }
      }
      for (final removal in source.removals) {
        product.removableIngredients.any((r) => r.id == removal.id)
            ? _removals.add(removal.id)
            : _lostRemovals.add(removal.label);
      }
      // Groups emptied by a catalog change get their defaults back in a cart
      // line; a saved composition never receives a choice nobody made.
      if (initialItem != null) {
        final emptied = product.modifierGroups
            .where(
              (g) =>
                  _choices.inGroup(g.id).isEmpty &&
                  initialItem.modifiers.any((m) => m.groupId == g.id),
            )
            .map((g) => g.id)
            .toSet();
        if (emptied.isNotEmpty) _choices.applyDefaults(only: emptied);
      }
      // A choice left in a hidden group could be neither seen nor removed.
      final hidden = _choices.pruneHidden();
      _droppedChoices.addAll(
        source.modifiers
            .where((m) => hidden.contains(m.groupId))
            .map((m) => m.optionLabel),
      );
      _quantity = source.quantity;
      final saved = source.preferences;
      _instructions = saved?.instructions ?? source.note ?? '';
      if (saved != null) {
        _spiceLevel = saved.spiceLevel ?? 'Normal';
        final group = product.modifierGroups
            .where((g) => g.id == 'piment')
            .firstOrNull;
        // The dish now has its own spice choice: the saved level is not sent.
        if (group != null && _spiceLevel != 'Normal') {
          _spiceLevel == 'Sans piment' && group.min == 0
              ? _lostRemovals.add('piment')
              : _droppedChoices.add('Piment : $_spiceLevel');
        }
        _preferences.addAll(saved.tags);
      }
    } else {
      _choices.applyDefaults();
    }
    final wanted = source?.variantId ?? variantId;
    final available = product.variants.where((v) => v.available).toList();
    final fallback =
        available.where((v) => v.isDefault).firstOrNull ??
        available.firstOrNull;
    // A cart line keeps its (possibly exhausted) variant so the customer
    // re-chooses explicitly; a stale link falls back to the default.
    _variant = wanted == null
        ? (savedItem == null ? fallback : null)
        : available.where((v) => v.id == wanted).firstOrNull ??
              (source == null ? fallback : null);
    if (_variant == null) lostVariant = source?.variantLabel;
    if (savedItem != null) {
      _stepIndex = totalSteps - 1;
      if (variantSatisfied &&
          _choices.complete &&
          savedItem.unitPrice != unitPrice) {
        priceChange = (saved: savedItem.unitPrice, today: unitPrice);
      }
    }
  }

  /// The cart line or saved composition these choices come from.
  final CartItem? _source;

  /// Label of the saved variant that can no longer be ordered.
  String? lostVariant;

  /// Unit prices when the composition was saved and when it was opened;
  /// null while they are equal or cannot be compared.
  ({int saved, int today})? priceChange;

  final List<String> _lostRemovals = [];
  bool _removalsConfirmed = false;

  /// Saved « Sans … » the kitchen no longer offers: the customer may receive
  /// an ingredient they avoid, so they confirm having read it.
  List<String> get lostRemovals => List.unmodifiable(_lostRemovals);
  bool get needsRemovalConfirmation =>
      _lostRemovals.isNotEmpty && !_removalsConfirmed;
  void confirmLostRemovals() {
    _removalsConfirmed = true;
    notifyListeners();
  }

  final List<String> _droppedChoices = [];

  /// Labels of saved choices removed because the catalog no longer offers
  /// them (shown once so the customer knows the composition changed).
  List<String> get droppedChoices => List.unmodifiable(_droppedChoices);

  final Product product;
  final CartItem? original;
  late final ModifierChoices _choices;
  ProductVariant? _variant;
  ProductVariant? get variant => _variant;
  bool get legacyNote => _source != null && _source.preferences == null;
  bool get genericSpiceAllowed =>
      !legacyNote && !product.modifierGroups.any((g) => g.id == 'piment');
  bool get genericPreferencesAllowed => !legacyNote;
  bool submitting = false;
  bool get variantSatisfied =>
      product.variants.isEmpty || _variant?.available == true;
  int get basePrice => product.basePrice + (_variant?.priceDelta ?? 0);

  int _stepIndex = 0;
  int _quantity = 1;
  String _instructions = '';
  String _spiceLevel = 'Normal';
  final Set<String> _preferences = <String>{};
  final Set<String> _removals = <String>{};
  String? _clearedNotice;

  /// Ids of the ingredients the customer wants left out (free).
  Set<String> get removals => Set.unmodifiable(_removals);

  /// Shown once after a change hid a group that held a choice.
  String? get clearedNotice => _clearedNotice;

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
      if (_choices.visible(g)) byStep.putIfAbsent(g.step, () => []).add(g);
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

  Set<String> selectedIn(String groupId) => _choices.inGroup(groupId);
  bool isSelected(String groupId, String optionId) =>
      selectedIn(groupId).contains(optionId);
  int quantityOf(String optionId) => _choices.quantityOf(optionId);
  int unitsIn(String groupId) => _choices.unitsIn(groupId);
  bool canIncrement(ModifierGroup g, ModifierOption o) =>
      !submitting && _choices.canIncrement(g, o);

  /// Every option id currently selected, across all groups.
  Set<String> get allSelectedOptionIds => _choices.all;

  // ------------------------------------------------------------------- rules

  /// Options incompatible with the current selection are blocked.
  bool isBlocked(ModifierGroup group, ModifierOption option) =>
      _choices.blockedReason(group, option) != null;

  String? blockedReason(ModifierGroup group, ModifierOption option) =>
      _choices.blockedReason(group, option);

  String? selectedIssue(ModifierGroup group, ModifierOption option) =>
      _choices.selectedIssue(group, option);

  bool groupSatisfied(ModifierGroup group) => _choices.satisfied(group);

  bool stepSatisfied(int index) {
    final list = steps;
    if (index >= list.length) return true;
    return list[index].groups.every(groupSatisfied);
  }

  bool get canContinue => variantSatisfied && stepSatisfied(_stepIndex);
  bool get isComplete =>
      product.available &&
      variantSatisfied &&
      _choices.complete &&
      !needsRemovalConfirmation;

  List<String> get missingRequirements => [
    if (!product.available) 'Ce produit est momentanément indisponible.',
    if (!variantSatisfied) 'Choisis une variante disponible.',
    ...product.modifierGroups
        .where((g) => _choices.visible(g) && !groupSatisfied(g))
        .map(requirementOf),
    if (needsRemovalConfirmation)
      'Lis et confirme l’ingrédient qui ne peut plus être retiré.',
  ];

  /// What an unsatisfied group still needs, in the customer's words.
  String requirementOf(ModifierGroup g) {
    final invalid = g.options
        .where((o) => selectedIssue(g, o) != null)
        .map((o) => o.label)
        .toList();
    if (invalid.isNotEmpty) {
      return '${g.title} : retire ${invalid.join(', ')} (indisponible ou incompatible)';
    }
    return g.min == g.max
        ? '${g.title} : ${g.min} choix requis'
        : '${g.title} : entre ${g.min} et ${g.max} choix';
  }

  // ----------------------------------------------------------------- actions

  void toggle(ModifierGroup group, ModifierOption option) {
    if (submitting) return;
    _change(() => _choices.toggle(group, option));
  }

  void setOptionQuantity(ModifierGroup group, ModifierOption option, int n) {
    if (submitting) return;
    _change(() => _choices.setQuantity(group, option, n));
  }

  void toggleRemoval(String id) {
    if (submitting || !product.removableIngredients.any((r) => r.id == id)) {
      return;
    }
    if (!_removals.remove(id)) _removals.add(id);
    notifyListeners();
  }

  /// Applies a choice change, then hides/clears dependent groups and gives
  /// defaults to the groups it revealed.
  void _change(void Function() apply) {
    final before = product.modifierGroups
        .where(_choices.visible)
        .map((g) => g.id)
        .toSet();
    apply();
    final cleared = _choices.pruneHidden();
    _choices.applyDefaults(
      only: product.modifierGroups
          .where((g) => _choices.visible(g) && !before.contains(g.id))
          .map((g) => g.id)
          .toSet(),
    );
    _clearedNotice = cleared.isEmpty
        ? null
        : cleared
              .map(
                (id) => product.modifierGroups
                    .firstWhere((g) => g.id == id)
                    .title
                    .toLowerCase(),
              )
              .map((t) => 'Choix de $t retirés')
              .join(' · ');
    notifyListeners();
  }

  void setVariant(ProductVariant value) {
    if (submitting || !value.available || !product.variants.contains(value)) {
      return;
    }
    _variant = value;
    notifyListeners();
  }

  void setSubmitting(bool value) {
    submitting = value;
    notifyListeners();
  }

  void setQuantity(int value) {
    if (submitting) return;
    _quantity = value.clamp(1, 20);
    notifyListeners();
  }

  void setInstructions(String value) {
    if (submitting) return;
    _instructions = value;
  }

  void setSpiceLevel(String value) {
    if (submitting) return;
    _spiceLevel = value;
    notifyListeners();
  }

  void togglePreference(String tag) {
    if (submitting) return;
    if (!_preferences.remove(tag)) _preferences.add(tag);
    notifyListeners();
  }

  void goTo(int index) {
    if (submitting) return;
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
              quantity: _choices.quantityOf(o.id),
            ),
          );
        }
      }
    }
    return result;
  }

  List<RemovableIngredient> get selectedRemovals => product.removableIngredients
      .where((r) => _removals.contains(r.id))
      .toList();

  int get modifiersTotal =>
      selectedModifiers.fold(0, (s, m) => s + m.lineDelta);
  int get unitPrice => basePrice + modifiersTotal;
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
    if (genericSpiceAllowed && _spiceLevel != 'Normal') {
      parts.add('Piment : $_spiceLevel');
    }
    if (genericPreferencesAllowed && _preferences.isNotEmpty) {
      parts.add(_preferences.join(', '));
    }
    if (_instructions.trim().isNotEmpty) parts.add(_instructions.trim());
    return parts.join(' · ');
  }

  CartItem buildCartItem() {
    if (!isComplete) {
      throw StateError('Complète les choix disponibles et compatibles.');
    }
    final note = composedNote;
    final item = CartItem.fromBuilder(
      id: original?.id ?? 'ci_${DateTime.now().microsecondsSinceEpoch}',
      product: product,
      variant: _variant,
      modifiers: selectedModifiers,
      quantity: _quantity,
      note: note.isEmpty ? null : note,
      removals: selectedRemovals,
    );
    return CartItem(
      kitchenId: item.kitchenId,
      provenance: item.provenance,
      preferences: legacyNote
          ? null
          : CustomerPreferences(
              spiceLevel: genericSpiceAllowed ? _spiceLevel : null,
              tags: List.of(_preferences),
              instructions: _instructions.trim(),
            ),
      id: item.id,
      productId: item.productId,
      productName: item.productName,
      imageAsset: item.imageAsset,
      unitBasePrice: item.unitBasePrice,
      variantId: item.variantId,
      variantLabel: item.variantLabel,
      quantity: item.quantity,
      createdAt: original?.createdAt ?? item.createdAt,
      updatedAt: item.updatedAt,
      modifiers: item.modifiers,
      removals: item.removals,
      note: item.note,
      allergens: allergens,
    );
  }
}
