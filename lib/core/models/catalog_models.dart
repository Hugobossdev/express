import 'package:flutter/foundation.dart';

import 'data_provenance.dart';
export 'data_provenance.dart';

/// Catalog domain models. All prices are integer XOF (FCFA).

@immutable
class Category {
  final String id;
  final String name;
  final String imageAsset;
  final String tagline;
  final String slug;

  const Category({
    required this.id,
    required this.name,
    required this.imageAsset,
    required this.tagline,
    this.slug = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'imageAsset': imageAsset,
    'tagline': tagline,
    'slug': slug,
  };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: json['id'] as String,
    name: json['name'] as String,
    imageAsset: json['imageAsset'] as String,
    tagline: json['tagline'] as String? ?? '',
    slug: json['slug'] as String? ?? '',
  );
}

@immutable
class ProductVariant {
  final String id;
  final String label;
  final int priceDelta;
  final bool available;
  final bool isDefault;

  const ProductVariant({
    required this.id,
    required this.label,
    this.priceDelta = 0,
    this.available = true,
    this.isDefault = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'priceDelta': priceDelta,
    'available': available,
    'isDefault': isDefault,
  };

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
    id: json['id'] as String,
    label: json['label'] as String,
    priceDelta: (json['priceDelta'] as num?)?.toInt() ?? 0,
    available: json['available'] as bool? ?? true,
    isDefault: json['isDefault'] as bool? ?? false,
  );
}

/// Quantity served in one plate (what the customer reads, never raw stock).
@immutable
class Serving {
  const Serving({
    required this.label,
    required this.quantity,
    required this.unit,
  });
  final String label, unit;
  final int quantity;
  String get text => '$quantity $unit $label';

  Map<String, dynamic> toJson() => {
    'label': label,
    'quantity': quantity,
    'unit': unit,
  };

  factory Serving.fromJson(Map<String, dynamic> json) => Serving(
    label: json['label'] as String,
    quantity: (json['quantity'] as num).toInt(),
    unit: json['unit'] as String,
  );

  static List<Serving> listFrom(Object? json) => [
    for (final s in json as List? ?? const [])
      Serving.fromJson(Map<String, dynamic>.from(s as Map)),
  ];
}

/// Where an option sits on the drawn plate, in % of its diameter.
@immutable
class PlateSlot {
  const PlateSlot(this.x, this.y, this.scale, this.layer);
  final int x, y, scale, layer;

  Map<String, dynamic> toJson() => {
    'x': x,
    'y': y,
    'scale': scale,
    'layer': layer,
  };

  /// Null when the kitchen set none (or an unreadable one): the role decides.
  static PlateSlot? tryParse(Object? json) => switch (json) {
    {
      'x': final int x,
      'y': final int y,
      'scale': final int scale,
      'layer': final int layer,
    } =>
      PlateSlot(x, y, scale, layer),
    _ => null,
  };
}

@immutable
class ModifierOption {
  final String id;
  final String label;
  final int priceDelta;
  final bool available;
  final bool isDefault;
  final String? imageAsset;

  /// Allergen labels, shown as warnings (traces are never guaranteed absent).
  final List<String> allergens;

  /// Ids of options (any group) that cannot be combined with this one.
  final List<String> incompatibleWith;

  final String? note;

  /// Max units of this option per dish (1 = plain on/off choice).
  final int maxQuantity;

  /// Served in one plate for one unit; for a mix, already halved by the server.
  final List<Serving> servings;

  /// The two bases of a 50/50 mix, empty otherwise.
  final List<String> mixOf;

  /// Options the kitchen recommends with this one.
  final List<String> pairsWith;

  /// Size applied to the base, in % (100 = standard plate).
  final int portionPercent;
  final int extraPrepMinutes;
  final PlateSlot? plate;

  const ModifierOption({
    required this.id,
    required this.label,
    this.priceDelta = 0,
    this.available = true,
    this.isDefault = false,
    this.imageAsset,
    this.allergens = const [],
    this.incompatibleWith = const [],
    this.note,
    this.maxQuantity = 1,
    this.servings = const [],
    this.mixOf = const [],
    this.pairsWith = const [],
    this.portionPercent = 100,
    this.extraPrepMinutes = 0,
    this.plate,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'priceDelta': priceDelta,
    'maxQuantity': maxQuantity,
    'available': available,
    'isDefault': isDefault,
    'imageAsset': imageAsset,
    'allergens': allergens,
    'incompatibleWith': incompatibleWith,
    'note': note,
    if (servings.isNotEmpty)
      'servings': servings.map((s) => s.toJson()).toList(),
    if (mixOf.isNotEmpty) 'mixOf': mixOf,
    if (pairsWith.isNotEmpty) 'pairsWith': pairsWith,
    if (portionPercent != 100) 'portionPercent': portionPercent,
    if (extraPrepMinutes != 0) 'extraPrepMinutes': extraPrepMinutes,
    if (plate != null) 'plate': plate!.toJson(),
  };

  factory ModifierOption.fromJson(Map<String, dynamic> json) => ModifierOption(
    id: json['id'] as String,
    label: json['label'] as String,
    priceDelta: (json['priceDelta'] as num?)?.toInt() ?? 0,
    available: json['available'] as bool? ?? true,
    isDefault: json['isDefault'] as bool? ?? false,
    imageAsset: json['imageAsset'] as String?,
    allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
    incompatibleWith:
        (json['incompatibleWith'] as List?)?.cast<String>() ?? const [],
    note: json['note'] as String?,
    maxQuantity: (json['maxQuantity'] as num?)?.toInt() ?? 1,
    servings: Serving.listFrom(json['servings']),
    mixOf: (json['mixOf'] as List?)?.cast<String>() ?? const [],
    pairsWith: (json['pairsWith'] as List?)?.cast<String>() ?? const [],
    portionPercent: (json['portionPercent'] as num?)?.toInt() ?? 100,
    extraPrepMinutes: (json['extraPrepMinutes'] as num?)?.toInt() ?? 0,
    plate: PlateSlot.tryParse(json['plate']),
  );
}

@immutable
class RemovableIngredient {
  final String id;
  final String label;
  const RemovableIngredient({required this.id, required this.label});

  Map<String, dynamic> toJson() => {'id': id, 'label': label};

  factory RemovableIngredient.fromJson(Map<String, dynamic> json) =>
      RemovableIngredient(
        id: json['id'] as String,
        label: json['label'] as String,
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
    this.visibleWhen = const [],
    this.role,
  });

  /// What the group is in the plate: base, portion, protein, side, sauce,
  /// extra or spice. Null on dishes published before roles existed.
  final String? role;

  /// Older dishes name their spice group « piment » (same rule as the server).
  bool get isSpice => role == 'spice' || (role == null && id == 'piment');

  /// Option ids, any one of which must be selected for this group to show
  /// (empty = always visible).
  final List<String> visibleWhen;

  bool get isRequired => min > 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'selection': selection.name,
    'min': min,
    'max': max,
    'step': step,
    'visibleWhen': visibleWhen,
    if (role != null) 'role': role,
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
    visibleWhen: (json['visibleWhen'] as List?)?.cast<String>() ?? const [],
    role: json['role'] as String?,
    options: (json['options'] as List)
        .map((e) => ModifierOption.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

enum ProductBadge { none, populaire, nouveau, bestSeller, promo }

/// Server catalog policy; the server still validates scheduling with delivery ETA.
@immutable
class CakePolicy {
  const CakePolicy({
    required this.minimumLeadHours,
    this.maximumAdvanceDays = 180,
  });
  final int minimumLeadHours;
  final int maximumAdvanceDays;

  factory CakePolicy.fromJson(Map<String, dynamic> json) => CakePolicy(
    minimumLeadHours: (json['minimumLeadHours'] as num?)?.toInt() ?? 36,
    maximumAdvanceDays: (json['maximumAdvanceDays'] as num?)?.toInt() ?? 180,
  );
  Map<String, dynamic> toJson() => {
    'minimumLeadHours': minimumLeadHours,
    'maximumAdvanceDays': maximumAdvanceDays,
  };
  DateTime earliest(DateTime now, int prepMinutes) => now.add(
    Duration(
      minutes: prepMinutes > minimumLeadHours * 60
          ? prepMinutes
          : minimumLeadHours * 60,
    ),
  );
  DateTime latest(DateTime now) => now.add(Duration(days: maximumAdvanceDays));
  bool allows(DateTime date, DateTime now, int prepMinutes) =>
      !date.isBefore(earliest(now, prepMinutes)) && !date.isAfter(latest(now));
}

@immutable
class ProductRating {
  const ProductRating(this.average, this.count);
  final double average;
  final int count;
  String get label =>
      '${average.toStringAsFixed(1).replaceAll('.', ',')} ($count avis)';
}

@immutable
class Product {
  final String? kitchenId;

  /// Notes publiées ; nul tant qu'il n'y en a aucune.
  final ProductRating? rating;

  /// Same dish across kitchens; null when it is linked to none.
  final String? offerId;
  final DataProvenance provenance;

  /// Texte de l'alerte allergènes : une liste non vérifiée le dit clairement.
  String get allergensNotice => provenance.allergensVerified
      ? allergens.join(', ')
      : '${allergens.join(', ')}. Liste non vérifiée : à confirmer auprès de la cuisine.';
  final String id;
  final String name;
  final String shortDescription;
  final String description;
  final String? portion;
  final String categoryId;
  final int basePrice;
  final String imageAsset;

  /// Small version of [imageAsset] for lists and cards (about 6× lighter).
  final String? thumbnail;
  String get listImage => thumbnail ?? imageAsset;
  final bool available;
  final bool configurable;
  final int prepMinutes;
  final ProductBadge badge;
  final List<String> allergens;
  final List<ProductVariant> variants;
  final List<ModifierGroup> modifierGroups;
  final List<String> tags;
  final List<RemovableIngredient> removableIngredients;
  final CakePolicy? cakePolicy;
  bool get isCake => cakePolicy != null;

  /// A plate the customer builds from a base, drawn as they choose.
  bool get isFormula => modifierGroups.any((g) => g.role == 'base');
  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    this.kitchenId,
    this.rating,
    this.offerId,
    this.provenance = const DataProvenance(),
    required this.id,
    required this.name,
    required this.shortDescription,
    required this.description,
    this.portion,
    required this.categoryId,
    required this.basePrice,
    required this.imageAsset,
    this.thumbnail,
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
    this.removableIngredients = const [],
  });

  Product copyWith({bool? available}) => Product(
    kitchenId: kitchenId,
    rating: rating,
    offerId: offerId,
    provenance: provenance,
    id: id,
    name: name,
    shortDescription: shortDescription,
    description: description,
    portion: portion,
    categoryId: categoryId,
    basePrice: basePrice,
    imageAsset: imageAsset,
    thumbnail: thumbnail,
    createdAt: createdAt,
    updatedAt: updatedAt,
    available: available ?? this.available,
    configurable: configurable,
    prepMinutes: prepMinutes,
    badge: badge,
    allergens: allergens,
    variants: variants,
    modifierGroups: modifierGroups,
    tags: tags,
    cakePolicy: cakePolicy,
    removableIngredients: removableIngredients,
  );

  Map<String, dynamic> toJson() => {
    'kitchenId': kitchenId,
    'offerId': offerId,
    'provenance': provenance.toJson(),
    'id': id,
    'name': name,
    'shortDescription': shortDescription,
    'description': description,
    'portion': portion,
    'categoryId': categoryId,
    'basePrice': basePrice,
    'imageAsset': imageAsset,
    if (thumbnail != null) 'thumbnail': thumbnail,
    'available': available,
    'configurable': configurable,
    'prepMinutes': prepMinutes,
    'badge': badge.name,
    'allergens': allergens,
    'tags': tags,
    'cakePolicy': cakePolicy?.toJson(),
    'removableIngredients': removableIngredients
        .map((r) => r.toJson())
        .toList(),
    'variants': variants.map((v) => v.toJson()).toList(),
    'modifierGroups': modifierGroups.map((g) => g.toJson()).toList(),
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    kitchenId: json['kitchenId'] as String?,
    offerId: json['offerId'] as String?,
    provenance: DataProvenance.fromJson(json['provenance']),
    id: json['id'] as String,
    name: json['name'] as String,
    shortDescription: json['shortDescription'] as String? ?? '',
    description: json['description'] as String? ?? '',
    portion: json['portion'] as String?,
    categoryId: json['categoryId'] as String,
    basePrice: (json['basePrice'] as num).toInt(),
    imageAsset: json['imageAsset'] as String,
    thumbnail: json['thumbnail'] as String?,
    available: json['available'] as bool? ?? true,
    configurable: json['configurable'] as bool? ?? false,
    prepMinutes: (json['prepMinutes'] as num?)?.toInt() ?? 20,
    badge: ProductBadge.values.firstWhere(
      (e) => e.name == json['badge'],
      orElse: () => ProductBadge.none,
    ),
    allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
    tags: (json['tags'] as List?)?.cast<String>() ?? const [],
    removableIngredients:
        (json['removableIngredients'] as List?)
            ?.map(
              (e) => RemovableIngredient.fromJson(e as Map<String, dynamic>),
            )
            .toList() ??
        const [],
    cakePolicy: json['cakePolicy'] is Map<String, dynamic>
        ? CakePolicy.fromJson(json['cakePolicy'] as Map<String, dynamic>)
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
