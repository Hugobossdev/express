import 'package:flutter/foundation.dart';

import 'catalog_models.dart';

/// A frozen (immutable) selected modifier line recorded at add-to-cart time.
@immutable
class SelectedModifier {
  final String groupId;
  final String groupTitle;
  final String optionId;
  final String optionLabel;
  final int priceDelta;

  const SelectedModifier({
    required this.groupId,
    required this.groupTitle,
    required this.optionId,
    required this.optionLabel,
    required this.priceDelta,
  });

  Map<String, dynamic> toJson() => {
    'groupId': groupId,
    'groupTitle': groupTitle,
    'optionId': optionId,
    'optionLabel': optionLabel,
    'priceDelta': priceDelta,
  };

  factory SelectedModifier.fromJson(Map<String, dynamic> json) =>
      SelectedModifier(
        groupId: json['groupId'] as String,
        groupTitle: json['groupTitle'] as String,
        optionId: json['optionId'] as String,
        optionLabel: json['optionLabel'] as String,
        priceDelta: (json['priceDelta'] as num).toInt(),
      );
}

@immutable
class CartItem {
  final String id;
  final String productId;
  final String productName;
  final String imageAsset;
  final String? variantId;
  final String? variantLabel;
  final List<SelectedModifier> modifiers;
  final int unitBasePrice;
  final int quantity;
  final String? note;
  final String? cakeMessage;
  final bool requiresSchedule;
  final List<String> allergens;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CartItem({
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
    this.note,
    this.cakeMessage,
    this.requiresSchedule = false,
    this.allergens = const [],
  });

  int get modifiersTotal => modifiers.fold(0, (sum, m) => sum + m.priceDelta);
  int get unitPrice => unitBasePrice + modifiersTotal;
  int get lineTotal => unitPrice * quantity;

  String get summaryLine => modifiers.isEmpty && cakeMessage == null
      ? (variantLabel ?? 'Recette classique')
      : [
          if (variantLabel != null) variantLabel!,
          ...modifiers.map((m) => m.optionLabel),
          if (cakeMessage != null) 'Message : $cakeMessage',
        ].join(' • ');

  CartItem copyWith({int? quantity, String? note}) => CartItem(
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
    note: note ?? this.note,
    cakeMessage: cakeMessage,
    requiresSchedule: requiresSchedule,
    allergens: allergens,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'productId': productId,
    'productName': productName,
    'imageAsset': imageAsset,
    'variantId': variantId,
    'variantLabel': variantLabel,
    'modifiers': modifiers.map((m) => m.toJson()).toList(),
    'unitBasePrice': unitBasePrice,
    'quantity': quantity,
    'note': note,
    if (cakeMessage != null) 'cake': {'message': cakeMessage},
    'requiresSchedule': requiresSchedule,
    'allergens': allergens,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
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
    note: json['note'] as String?,
    requiresSchedule: json['requiresSchedule'] == true,
    cakeMessage: json['cake'] is Map
        ? json['cake']['message'] as String?
        : null,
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
  }) {
    final now = DateTime.now();
    final allergens = <String>{...product.allergens};
    return CartItem(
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
      note: note,
      allergens: allergens.toList(),
    );
  }
}

@immutable
class Coupon {
  final String code;
  final String label;
  final int discount;
  final bool freeDelivery;

  const Coupon({
    required this.code,
    required this.label,
    this.discount = 0,
    this.freeDelivery = false,
  });

  Map<String, dynamic> toJson() => {
    'code': code,
    'label': label,
    'discount': discount,
    'freeDelivery': freeDelivery,
  };

  factory Coupon.fromJson(Map<String, dynamic> json) => Coupon(
    code: json['code'] as String,
    label: json['label'] as String,
    discount: (json['discount'] as num?)?.toInt() ?? 0,
    freeDelivery: json['freeDelivery'] as bool? ?? false,
  );
}

@immutable
class PriceQuote {
  final int subtotal;
  final int deliveryFee;
  final int serviceFee;
  final int discount;
  final String? quoteId;

  const PriceQuote({
    required this.subtotal,
    required this.deliveryFee,
    required this.serviceFee,
    this.discount = 0,
    this.quoteId,
  });

  int get total =>
      (subtotal + deliveryFee + serviceFee - discount).clamp(0, 1 << 31);
}
