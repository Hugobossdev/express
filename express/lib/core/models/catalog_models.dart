import 'package:flutter/foundation.dart';

/// Catalog domain models. All prices are integer XOF (FCFA).

@immutable
class Category {
  final String id;
  final String name;
  final String imageAsset;
  final String tagline;

  const Category({
    required this.id,
    required this.name,
    required this.imageAsset,
    required this.tagline,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'imageAsset': imageAsset,
    'tagline': tagline,
  };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as String,
    name: json['name'] as String,
    imageAsset: json['imageAsset'] as String,
    tagline: json['tagline'] as String? ?? '',
  );
}

@immutable
class ProductVariant {
  final String id;
  final String label;
  final int priceDelta;
  final bool available;

  const ProductVariant({
    required this.id,
    required this.label,
    this.priceDelta = 0,
    this.available = true,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'priceDelta': priceDelta,
    'available': available,
  };

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
    id: json['id'] as String,
    label: json['label'] as String,
    priceDelta: (json['priceDelta'] as num?)?.toInt() ?? 0,
    available: json['available'] as bool? ?? true,
  );
}

@immutable
class ModifierOption {
  final String id;
  final String label;
  final int priceDelta;
  final bool available;
  final String? imageAsset;

  /// Allergen labels, shown as warnings (traces are never guaranteed absent).
  final List<String> allergens;

  /// Ids of options (any group) that cannot be combined with this one.
  final List<String> incompatibleWith;

  /// All these option IDs must also be selected (within this product).
  final List<String> requiresOptionIds;

  final String? note;

  const ModifierOption({
    required this.id,
    required this.label,
    this.priceDelta = 0,
    this.available = true,
    this.imageAsset,
    this.allergens = const [],
    this.incompatibleWith = const [],
    this.requiresOptionIds = const [],
    this.note,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'priceDelta': priceDelta,
    'available': available,
    'imageAsset': imageAsset,
    'allergens': allergens,
    'incompatibleWith': incompatibleWith,
    'requiresOptionIds': requiresOptionIds,
    'note': note,
  };

  factory ModifierOption.fromJson(Map<String, dynamic> json) => ModifierOption(
    id: json['id'] as String,
    label: json['label'] as String,
    priceDelta: (json['priceDelta'] as num?)?.toInt() ?? 0,
    available: json['available'] as bool? ?? true,
    imageAsset: json['imageAsset'] as String?,
    allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
    incompatibleWith:
        (json['incompatibleWith'] as List?)?.cast<String>() ?? const [],
    requiresOptionIds:
        (json['requiresOptionIds'] as List?)?.cast<String>() ?? const [],
    note: json['note'] as String?,
  );
}

enum ModifierSelection { single, multiple }

@immutable
class ModifierGroup {
  final String id;
  final String title;
  final String? subtitle;
  final ModifierSelection selection;
  final int min;
  final int max;
  final List<ModifierOption> options;

  /// Builder step index this group belongs to (1-based).
  final int step;

  const ModifierGroup({
    required this.id,
    required this.title,
    required this.selection,
    required this.min,
    required this.max,
    required this.options,
    required this.step,
    this.subtitle,
  });

  bool get isRequired => min > 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'selection': selection.name,
    'min': min,
    'max': max,
    'step': step,
    'options': options.map((o) => o.toJson()).toList(),
  };

  factory ModifierGroup.fromJson(Map<String, dynamic> json) => ModifierGroup(
    id: json['id'] as String,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String?,
    selection: ModifierSelection.values.firstWhere(
      (e) => e.name == json['selection'],
      orElse: () => ModifierSelection.multiple,
    ),
    min: (json['min'] as num).toInt(),
    max: (json['max'] as num).toInt(),
    step: (json['step'] as num?)?.toInt() ?? 1,
    options: (json['options'] as List)
        .map((e) => ModifierOption.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

enum ProductBadge { none, populaire, nouveau, bestSeller, promo }

@immutable
class Product {
  final String id;
  final String name;
  final String shortDescription;
  final String description;
  final String categoryId;
  final int basePrice;
  final String imageAsset;
  final bool available;
  final bool configurable;
  final int prepMinutes;
  final ProductBadge badge;
  final List<String> allergens;
  final List<ProductVariant> variants;
  final List<ModifierGroup> modifierGroups;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final CakePolicy? cakePolicy;

  const Product({
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.description,
    required this.categoryId,
    required this.basePrice,
    required this.imageAsset,
    required this.createdAt,
    required this.updatedAt,
    this.available = true,
    this.configurable = false,
    this.prepMinutes = 20,
    this.badge = ProductBadge.none,
    this.allergens = const [],
    this.variants = const [],
    this.modifierGroups = const [],
    this.tags = const [],
    this.cakePolicy,
  });

  Product copyWith({bool? available}) => Product(
    id: id,
    name: name,
    shortDescription: shortDescription,
    description: description,
    categoryId: categoryId,
    basePrice: basePrice,
    imageAsset: imageAsset,
    createdAt: createdAt,
    updatedAt: DateTime.now(),
    available: available ?? this.available,
    configurable: configurable,
    prepMinutes: prepMinutes,
    badge: badge,
    allergens: allergens,
    variants: variants,
    modifierGroups: modifierGroups,
    tags: tags,
    cakePolicy: cakePolicy,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'shortDescription': shortDescription,
    'description': description,
    'categoryId': categoryId,
    'basePrice': basePrice,
    'imageAsset': imageAsset,
    'available': available,
    'configurable': configurable,
    'prepMinutes': prepMinutes,
    'badge': badge.name,
    'allergens': allergens,
    'tags': tags,
    'cakePolicy': cakePolicy?.toJson(),
    'variants': variants.map((v) => v.toJson()).toList(),
    'modifierGroups': modifierGroups.map((g) => g.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as String,
    name: json['name'] as String,
    shortDescription: json['shortDescription'] as String? ?? '',
    description: json['description'] as String? ?? '',
    categoryId: json['categoryId'] as String,
    basePrice: (json['basePrice'] as num).toInt(),
    imageAsset: json['imageAsset'] as String,
    available: json['available'] as bool? ?? true,
    configurable: json['configurable'] as bool? ?? false,
    prepMinutes: (json['prepMinutes'] as num?)?.toInt() ?? 20,
    badge: ProductBadge.values.firstWhere(
      (e) => e.name == json['badge'],
      orElse: () => ProductBadge.none,
    ),
    allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
    tags: (json['tags'] as List?)?.cast<String>() ?? const [],
    cakePolicy: json['cakePolicy'] is Map<String, dynamic>
        ? CakePolicy.fromJson(json['cakePolicy'])
        : null,
    variants:
        (json['variants'] as List?)
            ?.map((e) => ProductVariant.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
    modifierGroups:
        (json['modifierGroups'] as List?)
            ?.map((e) => ModifierGroup.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [],
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );
}

@immutable
class CakePolicy {
  final int minimumLeadHours,
      maximumAdvanceDays,
      messageMaxLength,
      notesMaxLength,
      quoteDecorationCount;
  final String messageOptionId, decorationGroupId;
  final List<String> quoteSizeOptionIds;
  CakePolicy.fromJson(Map<String, dynamic> json)
    : minimumLeadHours = (json['minimumLeadHours'] as num).toInt(),
      maximumAdvanceDays = (json['maximumAdvanceDays'] as num?)?.toInt() ?? 180,
      messageMaxLength = (json['messageMaxLength'] as num?)?.toInt() ?? 40,
      notesMaxLength = (json['notesMaxLength'] as num?)?.toInt() ?? 200,
      quoteDecorationCount =
          (json['quoteDecorationCount'] as num?)?.toInt() ?? 100,
      messageOptionId = json['messageOptionId'] as String? ?? 'cake_message',
      decorationGroupId =
          json['decorationGroupId'] as String? ?? 'grp_cake_decoration',
      quoteSizeOptionIds = List.unmodifiable(
        (json['quoteSizeOptionIds'] as List?)?.cast<String>() ??
            const <String>[],
      );
  Map<String, dynamic> toJson() => {
    'minimumLeadHours': minimumLeadHours,
    'maximumAdvanceDays': maximumAdvanceDays,
    'messageMaxLength': messageMaxLength,
    'notesMaxLength': notesMaxLength,
    'quoteDecorationCount': quoteDecorationCount,
    'messageOptionId': messageOptionId,
    'decorationGroupId': decorationGroupId,
    'quoteSizeOptionIds': quoteSizeOptionIds,
  };
}
