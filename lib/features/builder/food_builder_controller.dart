import 'dart:math' as math;

import 'package:flutter/foundation.dart' hide Category;

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:miadounou/core/state/builder_drafts.dart';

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
    this.budget,
    int? step,
    List<String> lostRemovals = const [],
    List<String> droppedChoices = const [],
  }) : original = initialItem,
       // Changes under way on a cart line prevail over the line itself.
       _source = savedItem ?? initialItem {
    _lostRemovals.addAll(lostRemovals);
    _droppedChoices.addAll(droppedChoices);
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
      if (initialItem != null && savedItem == null) {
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
            .where((g) => g.isSpice)
            .firstOrNull;
        // The dish now has its own spice choice: the saved level is not sent.
        if (group != null && _spiceLevel != 'Normal') {
          _spiceLevel == 'Sans piment' && group.min == 0
              ? _lostRemovals.add('piment')
              : _droppedChoices.add('Piment : $_spiceLevel');
        }
        for (final tag in saved.tags) {
          // « Sans oignon » is a real removal when the kitchen offers it (the
          // server converts it the same way), a mere note otherwise.
          final removable = _removableNamed(tag);
          removable == null
              ? _preferences.add(tag)
              : _removals.add(removable.id);
        }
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
    if (step != null) _stepIndex = step.clamp(0, totalSteps - 1);
  }

  /// What the customer wants to spend, when they came from their budget.
  BudgetCap? budget;

  /// Left of the budget with the current choices; negative when over.
  int? get remaining => switch (budget) {
    final b? => b.cap - b.fee - totalPrice,
    null => null,
  };

  /// The cap becomes what this plate costs: the customer's own decision.
  void raiseBudget() {
    final b = budget;
    if (b == null || submitting || remaining! >= 0) return;
    budget = (cap: b.fee + totalPrice, fee: b.fee);
    notifyListeners();
  }

  /// One change that lowers the bill: taking an extra off, or swapping for a
  /// cheaper choice. Smallest change that is enough first; if none is, the
  /// biggest saving first. Nothing is applied here.
  List<({String label, int saving, bool extra, VoidCallback apply})>
  get savings {
    final over = -(remaining ?? 0);
    if (over <= 0) return const [];
    final found =
        <({String label, int saving, bool extra, VoidCallback apply})>[];
    for (final g in product.modifierGroups) {
      for (final o in g.options.where((o) => isSelected(g.id, o.id))) {
        if (o.priceDelta > 0 && unitsIn(g.id) > g.min) {
          final n = quantityOf(o.id);
          found.add((
            label: n > 1 ? 'Retirer 1 ${o.label}' : 'Retirer ${o.label}',
            saving: o.priceDelta * _quantity,
            extra: g.role == 'extra',
            apply: () => setOptionQuantity(g, o, n - 1),
          ));
        }
        for (final r in replacementsFor(g, o)) {
          if (r.difference >= 0) continue;
          found.add((
            label: '${r.option.label} au lieu de ${o.label}',
            saving: -r.difference * _quantity,
            extra: false,
            apply: () => replace(g, o, r.option),
          ));
        }
      }
    }
    return found..sort((a, b) {
      final enoughA = a.saving >= over, enoughB = b.saving >= over;
      if (enoughA != enoughB) return enoughA ? -1 : 1;
      if (a.saving != b.saving) {
        return enoughA ? a.saving - b.saving : b.saving - a.saving;
      }
      // Between equal savings, an extra goes before a part of the dish.
      return (a.extra ? 0 : 1) - (b.extra ? 0 : 1);
    });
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
      !legacyNote && !product.modifierGroups.any((g) => g.isSpice);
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
    'Peu de sel',
    'Bien cuit',
    'Sauce à part',
    'Emballage séparé',
  ];

  /// Offered preferences, plus the saved ones no longer offered so the
  /// customer can take them off. Leaving an ingredient out is a removal.
  List<String> get preferenceOptions => [
    ..._preferences.where((p) => !preferenceTags.contains(p)),
    ...preferenceTags,
  ];

  static String _plain(String text) => text
      .toLowerCase()
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ûüù]'), 'u')
      .replaceAll('ç', 'c')
      .trim()
      .replaceFirst(RegExp(r's$'), '');

  RemovableIngredient? _removableNamed(String tag) => !tag.startsWith('Sans ')
      ? null
      : product.removableIngredients
            .where((r) => _plain(r.label) == _plain(tag.substring(5)))
            .firstOrNull;

  /// Instructions the kitchen cannot follow as written, said before the
  /// order rather than discovered on the plate.
  List<String> get instructionWarnings {
    final note = _instructions.toLowerCase();
    final asked = {
      for (final tag in _preferences)
        if (tag.startsWith('Sans ')) tag.substring(5),
      for (final m in RegExp(
        r"(?:sans|pas de|pas d['’])\s*([\p{L}]{3,})",
        unicode: true,
      ).allMatches(note))
        m.group(1)!,
    };
    final noSauce =
        _preferences.contains('Sauce à part') &&
        product.modifierGroups.any((g) => g.role == 'sauce') &&
        !selectedModifiers.any((m) => m.role == 'sauce');
    return [
      if (noSauce) '« Sauce à part » : tu n’as pas choisi de sauce.',
      for (final word in asked)
        if (_removableNamed('Sans $word') case final r?)
          if (!_removals.contains(r.id))
            'Pour un plat sans ${r.label.toLowerCase()}, utilise « Retirer des ingrédients » : une note ne suffit pas.'
          else
            ...const <String>[]
        else
          '« Sans $word » reste une demande : la cuisine ne peut pas le garantir pour ce plat.',
      if (RegExp(r'\b(double|extra|supplément|en plus)\b').hasMatch(note))
        'Un supplément se choisit dans la liste : une note n’en ajoute pas.',
    ];
  }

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

  /// « Conseillé avec … » when the kitchen pairs [option] with a choice
  /// already made in another group.
  String? adviceFor(ModifierGroup group, ModifierOption option) {
    for (final g in product.modifierGroups.where((g) => g.id != group.id)) {
      for (final o in g.options.where((o) => isSelected(g.id, o.id))) {
        if (option.pairsWith.contains(o.id) ||
            o.pairsWith.contains(option.id)) {
          return 'Conseillé avec ${o.label}';
        }
      }
    }
    return null;
  }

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

  /// Selectable options that could stand in for [option] with every other
  /// choice kept, and what each would change in the price of one plate.
  List<({ModifierOption option, int difference})> replacementsFor(
    ModifierGroup group,
    ModifierOption option,
  ) {
    final without = _choices.copy();
    without.selected[group.id] = {...without.inGroup(group.id)}
      ..remove(option.id);
    final paid =
        option.priceDelta * (without.quantities.remove(option.id) ?? 1);
    return [
      for (final o in group.options)
        if (o.id != option.id &&
            !_choices.contains(group.id, o.id) &&
            without.blockedReason(group, o) == null)
          (option: o, difference: o.priceDelta - paid),
    ];
  }

  void replace(ModifierGroup group, ModifierOption from, ModifierOption to) {
    if (submitting) return;
    _change(() {
      if (_choices.contains(group.id, from.id)) _choices.toggle(group, from);
      _choices.toggle(group, to);
    });
  }

  /// Options the customer took off: a default never brings them back.
  final Set<String> _declined = {};
  ModifierChoices? _beforeClear;
  bool get canUndoClear => _beforeClear != null && !submitting;

  /// Back to the plate as it was before a change hid some choices.
  void undoClear() {
    final before = _beforeClear;
    if (before == null || submitting) return;
    _restoreChoices(before);
    _beforeClear = null;
    _clearedNotice = null;
    notifyListeners();
  }

  void _restoreChoices(ModifierChoices from) {
    _choices.selected
      ..clear()
      ..addAll({
        for (final e in from.selected.entries) e.key: {...e.value},
      });
    _choices.quantities
      ..clear()
      ..addAll(from.quantities);
  }

  /// Applies a choice change, then hides/clears dependent groups and gives
  /// defaults to the groups it revealed.
  void _change(void Function() apply) {
    final previous = _choices.copy();
    final names = {
      for (final m in selectedModifiers) m.optionId: m.optionLabel,
    };
    final before = product.modifierGroups
        .where(_choices.visible)
        .map((g) => g.id)
        .toSet();
    apply();
    _declined
      ..addAll(previous.all.difference(_choices.all))
      ..removeAll(_choices.all);
    final cleared = _choices.pruneHidden();
    final revealed = product.modifierGroups
        .where((g) => _choices.visible(g) && !before.contains(g.id))
        .toList();
    _choices.applyDefaults(only: revealed.map((g) => g.id).toSet());
    for (final g in revealed.where((g) => g.min == 0)) {
      _choices.selected[g.id]?.removeAll(_declined);
    }
    _clearedNotice = cleared.isEmpty
        ? null
        : cleared
              .map((id) {
                final title = product.modifierGroups
                    .firstWhere((g) => g.id == id)
                    .title
                    .toLowerCase();
                final lost = previous.inGroup(id).map((o) => names[o]).nonNulls;
                return 'Choix de $title retirés${lost.isEmpty ? '' : ' (${lost.join(', ')})'}';
              })
              .join(' · ');
    _beforeClear = cleared.isEmpty ? null : previous;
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
    notifyListeners();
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

  /// Size of the base in %, set by the portion step.
  int get _portionPercent => [
    for (final g in product.modifierGroups.where((g) => g.role == 'portion'))
      for (final o in g.options)
        if (isSelected(g.id, o.id)) o.portionPercent,
  ].fold(100, (_, percent) => percent);

  /// What one plate holds with the current choices.
  List<Serving> get servings => [
    for (final m in selectedModifiers) ...m.servings,
  ];

  /// The slowest choice decides, as on the server.
  int get prepMinutes =>
      product.prepMinutes +
      [
        for (final g in product.modifierGroups)
          for (final o in g.options)
            if (isSelected(g.id, o.id)) o.extraPrepMinutes,
      ].fold(0, math.max);

  List<SelectedModifier> get selectedModifiers {
    final result = <SelectedModifier>[];
    final portion = _portionPercent;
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
              role: g.role,
              servings: [
                for (final s in o.servings)
                  Serving(
                    label: s.label,
                    unit: s.unit,
                    // The server refuses a formula whose size is not whole.
                    quantity:
                        s.quantity *
                        _choices.quantityOf(o.id) *
                        (g.role == 'base' ? portion : 100) ~/
                        100,
                  ),
              ],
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
    return draftItem();
  }

  /// The choices as they stand, possibly incomplete: to keep, not to order.
  CartItem draftItem() {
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
      offerId: item.offerId,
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
