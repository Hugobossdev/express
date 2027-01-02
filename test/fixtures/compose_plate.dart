import 'dart:convert';
import 'dart:io';

import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/catalog_decoder.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

/// Assiette SYNTHÉTIQUE partagée octet pour octet avec les tests du serveur.
final plateFile = File('test/fixtures/compose-plate.json');
final Map<String, dynamic> plate = jsonDecode(plateFile.readAsStringSync());

Map<String, dynamic> get _product =>
    jsonDecode(jsonEncode(plate['product'])) as Map<String, dynamic>;

/// Le plat tel que l'API publique l'envoie ; [edit] modifie le JSON brut.
Product plateProduct([void Function(Map<String, dynamic> json)? edit]) {
  final json = _product;
  final resolved = plate['publicOptions'] as Map<String, dynamic>;
  for (final group in json['modifierGroups'] as List) {
    for (final option in group['options'] as List) {
      (option as Map).addAll(
        (resolved[option['id']] as Map<String, dynamic>?) ?? <String, dynamic>{},
      );
    }
  }
  edit?.call(json);
  return decodeCatalogProduct({
    'id': 'plate',
    'kitchenId': 'kitchen',
    'offerId': 'offer',
    'currency': 'XOF',
    'available': true,
    'configurable': true,
    'description': '',
    'createdAt': '2026-01-01T00:00:00.000Z',
    'updatedAt': '2026-01-01T00:00:00.000Z',
    ...json,
  });
}

Map<String, dynamic> optionJson(Map<String, dynamic> product, String id) =>
    (product['modifierGroups'] as List)
        .expand((g) => g['options'] as List)
        .firstWhere((o) => o['id'] == id);

extension PlateChoices on FoodBuilderController {
  (ModifierGroup, ModifierOption) option(String id) {
    for (final g in product.modifierGroups) {
      for (final o in g.options) {
        if (o.id == id) return (g, o);
      }
    }
    throw StateError('option $id');
  }

  void pick(String id, [int quantity = 1]) {
    final (g, o) = option(id);
    setOptionQuantity(g, o, quantity);
  }

  /// Exactement ces choix, rien des valeurs par défaut.
  void compose(Map<String, dynamic> options) {
    for (final id in [...allSelectedOptionIds]) {
      if (!options.containsKey(id)) pick(id, 0);
    }
    options.forEach((id, quantity) => pick(id, quantity as int));
  }
}

const plateChoices = {'mixte': 1, 'normale': 1, 'poulet': 1, 'crudites': 1};
