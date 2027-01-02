import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'catalog_models.dart';

/// A frozen (immutable) selected modifier line recorded at add-to-cart time.
@immutable
class SelectedModifier {
  final String groupId;
  final String groupTitle;
  final String optionId;
  final String optionLabel;

  /// Unit price of one portion of this option.
  final int priceDelta;
  final int quantity;

  const SelectedModifier({
    required this.groupId,
    required this.groupTitle,
    required this.optionId,
    required this.optionLabel,
    required this.priceDelta,
    this.quantity = 1,
    this.role,
    this.servings = const [],
  });

  /// Frozen with the line: what this choice is, and what one plate holds.
  final String? role;
  final List<Serving> servings;

  int get lineDelta => priceDelta * quantity;

  Map<String, dynamic> toJson() => {
    'groupId': groupId,
    'groupTitle': groupTitle,
    'optionId': optionId,
    'optionLabel': optionLabel,
    'priceDelta': priceDelta,
    'quantity': quantity,
    if (role != null) 'role': role,
    if (servings.isNotEmpty)
      'servings': servings.map((s) => s.toJson()).toList(),
  };

  factory SelectedModifier.fromJson(Map<String, dynamic> json) =>
      SelectedModifier(
        groupId: json['groupId'] as String,
        groupTitle: json['groupTitle'] as String,
        optionId: json['optionId'] as String,
        optionLabel: json['optionLabel'] as String,
        priceDelta: (json['priceDelta'] as num).toInt(),
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        role: json['role'] as String?,
        servings: Serving.listFrom(json['servings']),
      );
}

/// Single place that formats a selected option: "2× Fromage" or "Fromage".
String modifierLabel(SelectedModifier m) =>
    m.quantity > 1 ? '${m.quantity}× ${m.optionLabel}' : m.optionLabel;

@immutable
class CustomerPreferences {
  const CustomerPreferences({
    this.spiceLevel,
    this.tags = const [],
    this.instructions = '',
  });
  final String? spiceLevel;
  final List<String> tags;
  final String instructions;
  Map<String, dynamic> toJson() => {
    'spiceLevel': spiceLevel,
    'tags': tags,
    'instructions': instructions,
  };
  factory CustomerPreferences.fromJson(Map<String, dynamic> j) =>
      CustomerPreferences(
        spiceLevel: j['spiceLevel'] as String?,
        tags: (j['tags'] as List).cast<String>(),
        instructions: j['instructions'] as String,
      );
}

@immutable
class CartItem {
  final String? kitchenId;

  /// Same dish across kitchens; null when it is linked to none.
  final String? offerId;
  final DataProvenance provenance;
  final CustomerPreferences? preferences;
  final String id;
  final String productId;
  final String productName;
  final String imageAsset;
  final String? variantId;
  final String? variantLabel;
  final List<SelectedModifier> modifiers;
  final List<RemovableIngredient> removals;
  final int unitBasePrice;
  final int quantity;
  final String? note;
  final List<String> allergens;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CartItem({
    this.kitchenId,
    this.offerId,
    this.provenance = const DataProvenance(),
    this.preferences,
    required this.id,
    required this.productId,
    required this.productName,
    required this.imageAsset,
    required this.unitBasePrice,
    required this.quantity,
    required this.createdAt,
    required this.updatedAt,
    this.variantId,
    this.variantLabel,
    this.modifiers = const [],
    this.removals = const [],
    this.note,
    this.allergens = const [],
  });

  /// What one plate holds, in the order of the recipe.
  List<Serving> get servings => [for (final m in modifiers) ...m.servings];

  /// Two lines are the same plate only when everything the kitchen reads is.
  String get recipeKey => jsonEncode([
    kitchenId,
    productId,
    variantId,
    [for (final m in modifiers) '${m.groupId}/${m.optionId}×${m.quantity}']
      ..sort(),
    [for (final r in removals) r.id]..sort(),
    note ?? '',
    preferences == null
        ? null
        : [
            preferences!.spiceLevel,
            [...preferences!.tags]..sort(),
            preferences!.instructions,
          ],
  ]);

  int get modifiersTotal => modifiers.fold(0, (sum, m) => sum + m.lineDelta);
  int get unitPrice => unitBasePrice + modifiersTotal;
  int get lineTotal => unitPrice * quantity;

  String get summaryLine => [
    if (variantLabel != null) variantLabel!,
    ...modifiers.map(modifierLabel),
    ...removals.map((r) => 'Sans ${r.label}'),
  ].join(' • ').ifEmpty('Recette classique');

  CartItem copyWith({int? quantity, String? note}) => CartItem(
    kitchenId: kitchenId,
    offerId: offerId,
    provenance: provenance,
    preferences: preferences,
    id: id,
    productId: productId,
    productName: productName,
    imageAsset: imageAsset,
    unitBasePrice: unitBasePrice,
    quantity: quantity ?? this.quantity,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
    variantId: variantId,
    variantLabel: variantLabel,
    modifiers: modifiers,
    removals: removals,
    note: note ?? this.note,
    allergens: allergens,
  );

  Map<String, dynamic> toJson() => {
    'kitchenId': kitchenId,
    'offerId': offerId,
    'provenance': provenance.toJson(),
    if (preferences != null) 'preferences': preferences!.toJson(),
    'id': id,
    'productId': productId,
    'productName': productName,
    'imageAsset': imageAsset,
    'variantId': variantId,
    'variantLabel': variantLabel,
    'modifiers': modifiers.map((m) => m.toJson()).toList(),
    'removals': removals.map((r) => r.toJson()).toList(),
    'unitBasePrice': unitBasePrice,
    'quantity': quantity,
    'note': note,
    'allergens': allergens,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    kitchenId: json['kitchenId'] as String?,
    offerId: json['offerId'] as String?,
    provenance: DataProvenance.fromJson(json['provenance']),
    preferences: json['preferences'] == null
        ? null
        : CustomerPreferences.fromJson(
            Map<String, dynamic>.from(json['preferences']),
          ),
    id: json['id'] as String,
    productId: json['productId'] as String,
    productName: json['productName'] as String,
    imageAsset: json['imageAsset'] as String,
    unitBasePrice: (json['unitBasePrice'] as num).toInt(),
    quantity: (json['quantity'] as num).toInt(),
    variantId: json['variantId'] as String?,
    variantLabel: json['variantLabel'] as String?,
    modifiers:
        (json['modifiers'] as List?)
            ?.map((e) => SelectedModifier.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
    removals:
        (json['removals'] as List?)
            ?.map(
              (e) => RemovableIngredient.fromJson(e as Map<String, dynamic>),
            )
            .toList() ??
        const [],
    note: json['note'] as String?,
    allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  static CartItem fromBuilder({
    required String id,
    required Product product,
    required ProductVariant? variant,
    required List<SelectedModifier> modifiers,
    required int quantity,
    String? note,
    List<RemovableIngredient> removals = const [],
  }) {
    final now = DateTime.now();
    final allergens = <String>{...product.allergens};
    return CartItem(
      kitchenId: product.kitchenId,
      offerId: product.offerId,
      provenance: product.provenance,
      id: id,
      productId: product.id,
      productName: product.name,
      imageAsset: product.imageAsset,
      unitBasePrice: product.basePrice + (variant?.priceDelta ?? 0),
      quantity: quantity,
      createdAt: now,
      updatedAt: now,
      variantId: variant?.id,
      variantLabel: variant?.label,
      modifiers: List.unmodifiable(modifiers),
      removals: List.unmodifiable(removals),
      note: note,
      allergens: allergens.toList(),
    );
  }
}

@immutable
class Coupon {
  final DateTime? startsAt, expiresAt;
  final bool? active;
  final int? minimumTotal, usedCount, maxUses;
  bool get unavailable =>
      active == false ||
      (startsAt?.isAfter(DateTime.now()) ?? false) ||
      (expiresAt != null && !expiresAt!.isAfter(DateTime.now())) ||
      (usedCount != null && maxUses != null && usedCount! >= maxUses!);
  final String code;
  final String label;
  final int discount;
  final bool freeDelivery;

  const Coupon({
    this.startsAt,
    this.expiresAt,
    this.active,
    this.minimumTotal,
    this.usedCount,
    this.maxUses,
    required this.code,
    required this.label,
    this.discount = 0,
    this.freeDelivery = false,
  });

  Map<String, dynamic> toJson() => {
    'startsAt': startsAt?.toIso8601String(),
    'expiresAt': expiresAt?.toIso8601String(),
    'active': active,
    'minimumTotal': minimumTotal,
    'usedCount': usedCount,
    'maxUses': maxUses,
    'code': code,
    'label': label,
    'discount': discount,
    'freeDelivery': freeDelivery,
  };

  factory Coupon.fromJson(Map<String, dynamic> json) => Coupon(
    startsAt: json['startsAt'] == null
        ? null
        : DateTime.parse(json['startsAt']),
    expiresAt: json['expiresAt'] == null
        ? null
        : DateTime.parse(json['expiresAt']),
    active: json['active'] as bool?,
    minimumTotal: json['minimumTotal'] as int?,
    usedCount: json['usedCount'] as int?,
    maxUses: json['maxUses'] as int?,
    code: json['code'] as String,
    label: json['label'] as String,
    discount: (json['discount'] as num?)?.toInt() ?? 0,
    freeDelivery: json['freeDelivery'] as bool? ?? false,
  );
}

@immutable
/// Ce que l'abonnement peut couvrir dans ce panier, et ce qui est employé.
class IncludedMeals {
  IncludedMeals.fromJson(Map<String, dynamic> json)
    : available = json['available'] as int,
      max = json['max'] as int,
      used = json['used'] as int,
      deliveryIncluded = json['deliveryIncluded'] as bool,
      reason = (json['reason'] as Map?)?['message'] as String?;
  final int available, max, used;
  final bool deliveryIncluded;

  /// Pourquoi aucun repas ne s'applique ici.
  final String? reason;
}

class PriceQuote {
  final int? serverTotal;
  final int subtotal;
  final int deliveryFee;
  final int serviceFee;
  final int discount;

  /// Part des plats payée par l'abonnement : ni une remise, ni un paiement.
  final int coveredAmount;

  /// Nul : aucun abonnement à employer.
  final IncludedMeals? includedMeals;
  final String? quoteId;
  final DateTime? expiresAt;

  /// How long the server keeps this quote (its `expiresAt - createdAt`).
  /// Counted from reception, it does not depend on the phone's clock.
  final Duration? validFor;
  final List<CartItem>? items;

  const PriceQuote({
    this.serverTotal,
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    this.discount = 0,
    this.coveredAmount = 0,
    this.includedMeals,
    this.quoteId,
    this.expiresAt,
    this.validFor,
    this.items,
  });

  int get total =>
      serverTotal ??
      (subtotal + deliveryFee + serviceFee - discount - coveredAmount).clamp(
        0,
        1 << 31,
      );
}

/// Confirmed server cart. A null timestamp represents a cart not created yet.
class CartSnapshot {
  const CartSnapshot(this.items, {this.updatedAt});
  final List<CartItem> items;
  final String? updatedAt;
}

class OrderPageResult<T> {
  const OrderPageResult(this.items, {this.nextCursor});
  final List<T> items;
  final String? nextCursor;
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
