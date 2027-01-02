import '../models/catalog_models.dart';
import 'api_values.dart';

Product decodeCatalogProduct(dynamic value) {
  final j = ApiValues.map(value, 'produit');
  final price = ApiValues.integer(j['basePriceMinor'], 'prix');
  final category = j['category'] == null
      ? null
      : ApiValues.map(j['category'], 'catégorie');
  final metadata = j['metadata'] == null
      ? <String, dynamic>{}
      : ApiValues.map(j['metadata'], 'métadonnées');
  final variants = ApiValues.list(j['variants'] ?? [], 'variantes').map((raw) {
    final v = ApiValues.map(raw, 'variante');
    return ProductVariant(
      id: ApiValues.text(v['id'], 'identifiant variante'),
      label: ApiValues.text(v['name'], 'nom variante'),
      priceDelta: ApiValues.integer(v['priceMinor'], 'prix variante') - price,
      available: ApiValues.boolean(v['available'], 'disponibilité variante'),
      isDefault: v['isDefault'] == null
          ? false
          : ApiValues.boolean(v['isDefault'], 'variante par défaut'),
    );
  }).toList();
  final groups = ApiValues.list(j['modifierGroups'] ?? [], 'groupes').map((
    raw,
  ) {
    final g = ApiValues.map(raw, 'groupe');
    if (!['single', 'multiple'].contains(g['selection'])) {
      ApiValues.invalid('sélection');
    }
    final options = ApiValues.list(g['options'], 'options').map((raw) {
      final o = ApiValues.map(raw, 'option');
      return ModifierOption(
        id: ApiValues.text(o['id'], 'identifiant option'),
        label: ApiValues.text(o['label'] ?? o['name'], 'nom option'),
        priceDelta: ApiValues.integer(
          o['priceDelta'],
          'supplément',
          min: -2147483647,
        ),
        available: ApiValues.boolean(o['available'], 'disponibilité option'),
        isDefault: o['isDefault'] == null
            ? false
            : ApiValues.boolean(o['isDefault'], 'choix par défaut'),
        allergens: ApiValues.strings(o['allergens'] ?? [], 'allergènes option'),
        incompatibleWith: ApiValues.strings(
          o['incompatibleWith'] ?? [],
          'incompatibilités',
        ),
        note: _optionalText(o['note']),
        maxQuantity: ApiValues.integer(
          o['maxQuantity'] ?? 1,
          'quantité max option',
          min: 1,
          max: 100,
        ),
        imageAsset: _optionalText(o['imageUrl']),
        servings: [
          for (final raw in ApiValues.list(o['servings'] ?? [], 'portions'))
            _serving(ApiValues.map(raw, 'portion')),
        ],
        mixOf: ApiValues.strings(o['mixOf'] ?? [], 'mélange'),
        pairsWith: ApiValues.strings(o['pairsWith'] ?? [], 'associations'),
        portionPercent: ApiValues.integer(
          o['portionPercent'] ?? 100,
          'taille de portion',
          min: 10,
          max: 500,
        ),
        extraPrepMinutes: ApiValues.integer(
          o['extraPrepMinutes'] ?? 0,
          'préparation option',
          max: 1440,
        ),
        plate: PlateSlot.tryParse(o['plate']),
      );
    }).toList();
    final min = ApiValues.integer(g['min'], 'minimum', max: 100);
    final max = ApiValues.integer(g['max'], 'maximum', min: min, max: 100);
    if (options.map((o) => o.id).toSet().length != options.length ||
        (g['selection'] == 'single' && max > 1)) {
      ApiValues.invalid('contraintes des options');
    }
    return ModifierGroup(
      id: ApiValues.text(g['id'], 'identifiant groupe'),
      title: ApiValues.text(g['title'], 'titre groupe'),
      subtitle: _optionalText(g['subtitle']),
      selection: g['selection'] == 'single'
          ? ModifierSelection.single
          : ModifierSelection.multiple,
      min: min,
      max: max,
      step: ApiValues.integer(g['step'] ?? 1, 'étape', min: 1, max: 100),
      visibleWhen: ApiValues.strings(g['visibleWhen'] ?? [], 'conditions'),
      options: options,
      role: _optionalText(g['role']),
    );
  }).toList();
  if (variants.map((v) => v.id).toSet().length != variants.length ||
      groups.map((g) => g.id).toSet().length != groups.length) {
    ApiValues.invalid('identifiants dupliqués');
  }
  final cake = metadata['cakeBuilder'];
  if (cake != null) {
    final policy = ApiValues.map(cake, 'politique gâteau');
    ApiValues.integer(
      policy['minimumLeadHours'],
      'délai gâteau',
      min: 1,
      max: 4320,
    );
    ApiValues.integer(
      policy['maximumAdvanceDays'] ?? 180,
      'anticipation gâteau',
      min: 1,
      max: 180,
    );
  }
  if (j['currency'] != 'XOF') ApiValues.invalid('devise');
  final removable =
      ApiValues.list(
        j['removableIngredients'] ?? [],
        'ingrédients retirables',
      ).map((raw) {
        final r = ApiValues.map(raw, 'ingrédient retirable');
        return RemovableIngredient(
          id: ApiValues.text(r['id'], 'identifiant ingrédient'),
          label: ApiValues.text(r['label'], 'nom ingrédient'),
        );
      }).toList();
  return Product(
    id: ApiValues.text(j['id'], 'identifiant produit'),
    name: ApiValues.text(j['name'], 'nom produit'),
    kitchenId: j['kitchenId'] == null
        ? null
        : ApiValues.text(j['kitchenId'], 'cuisine'),
    offerId: j['offerId'] as String?,
    rating: switch (j['rating']) {
      {'average': final num average, 'count': final int count} when count > 0 =>
        ProductRating(average.toDouble(), count),
      _ => null,
    },
    provenance: DataProvenance.fromJson(metadata),
    shortDescription: j['description'] as String? ?? '',
    description: j['description'] as String? ?? '',
    portion: metadata['portion'] as String?,
    categoryId: category == null
        ? ''
        : ApiValues.text(category['id'], 'identifiant catégorie'),
    basePrice: price,
    imageAsset: j['imageUrl'] as String? ?? '',
    thumbnail: switch (metadata['photo']) {
      {'thumbnailUrl': final String url} when url.startsWith('https://') => url,
      _ => null,
    },
    available: ApiValues.boolean(j['available'], 'disponibilité'),
    // Options and removals are only reachable through the configurator.
    configurable:
        ApiValues.boolean(j['configurable'], 'personnalisation') ||
        groups.isNotEmpty ||
        removable.isNotEmpty,
    prepMinutes: ApiValues.integer(j['prepMinutes'], 'préparation', max: 10080),
    badge:
        ProductBadge.values
            .where((b) => b.name == metadata['badge'])
            .firstOrNull ??
        ProductBadge.none,
    allergens: ApiValues.strings(j['allergens'] ?? [], 'allergènes'),
    tags: ApiValues.strings(j['tags'] ?? [], 'tags'),
    variants: variants,
    modifierGroups: groups,
    removableIngredients: removable,
    cakePolicy: cake == null
        ? null
        : CakePolicy.fromJson(Map<String, dynamic>.from(cake)),
    createdAt: ApiValues.date(j['createdAt'], 'création produit'),
    updatedAt: ApiValues.date(j['updatedAt'], 'mise à jour produit'),
  );
}

Serving _serving(Map<String, dynamic> s) => Serving(
  label: ApiValues.text(s['label'], 'nom portion'),
  quantity: ApiValues.integer(s['quantity'], 'quantité portion', min: 1),
  unit: ApiValues.text(s['unit'], 'unité portion'),
);

/// Optional display text: blank or non-string values are ignored.
String? _optionalText(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
