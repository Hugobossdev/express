import 'package:flutter_test/flutter_test.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:miadounou/core/repositories/catalog_decoder.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

Map<String, dynamic> _apiProduct({
  required bool configurable,
  List<Map<String, dynamic>> groups = const [],
}) => {
  'id': 'p1',
  'name': 'Bol',
  'basePriceMinor': 2500,
  'currency': 'XOF',
  'available': true,
  'configurable': configurable,
  'prepMinutes': 20,
  'createdAt': '2026-11-01T00:00:00.000Z',
  'updatedAt': '2026-11-01T00:00:00.000Z',
  'modifierGroups': groups,
};

final _baseGroup = <String, dynamic>{
  'id': 'base',
  'title': 'Base',
  'subtitle': '  Choisis ta base  ',
  'selection': 'single',
  'min': 1,
  'max': 1,
  'options': [
    {
      'id': 'riz',
      'label': 'Riz',
      'priceDelta': 0,
      'available': true,
      'note': '   ',
    },
    {
      'id': 'attieke',
      'label': 'Attiéké',
      'priceDelta': 200,
      'available': false,
      'note': 'Revient demain',
    },
  ],
};

const _sauce = ModifierGroup(
  id: 'sauce',
  title: 'Sauce',
  selection: ModifierSelection.multiple,
  min: 0,
  max: 2,
  step: 1,
  options: [
    ModifierOption(id: 'pim', label: 'Piment', incompatibleWith: ['doux']),
    ModifierOption(id: 'doux', label: 'Sauce douce'),
    ModifierOption(id: 'arachide', label: 'Arachide', available: false),
  ],
);

void main() {
  group('Décodage catalogue', () {
    test('des groupes d’options rendent le produit personnalisable', () {
      final product = decodeCatalogProduct(
        _apiProduct(configurable: false, groups: [_baseGroup]),
      );
      expect(product.configurable, isTrue);
    });

    test('sans groupe, le drapeau serveur est conservé', () {
      expect(
        decodeCatalogProduct(_apiProduct(configurable: false)).configurable,
        isFalse,
      );
    });

    test('sous-titre et note sont nettoyés, les blancs ignorés', () {
      final group = decodeCatalogProduct(
        _apiProduct(configurable: true, groups: [_baseGroup]),
      ).modifierGroups.single;
      expect(group.subtitle, 'Choisis ta base');
      expect(group.options[0].note, isNull);
      expect(group.options[1].note, 'Revient demain');
    });
  });

  group('Choix restaurés devenus invalides', () {
    test('une option indisponible déjà choisie est signalée', () {
      final choices = ModifierChoices(
        [_sauce],
        initial: {
          'sauce': {'arachide'},
        },
      );
      expect(
        choices.selectedIssue(_sauce, _sauce.options[2]),
        contains('Plus disponible'),
      );
      expect(choices.satisfied(_sauce), isFalse);
    });

    test('deux choix incompatibles restaurés sont signalés', () {
      final choices = ModifierChoices(
        [_sauce],
        initial: {
          'sauce': {'pim', 'doux'},
        },
      );
      expect(
        choices.selectedIssue(_sauce, _sauce.options[1]),
        contains('Piment'),
      );
      expect(
        choices.selectedIssue(_sauce, _sauce.options[0]),
        contains('Sauce douce'),
      );
    });

    test('un choix valide ou non sélectionné n’a pas d’alerte', () {
      final choices = ModifierChoices(
        [_sauce],
        initial: {
          'sauce': {'doux'},
        },
      );
      expect(choices.selectedIssue(_sauce, _sauce.options[1]), isNull);
      expect(choices.selectedIssue(_sauce, _sauce.options[0]), isNull);
    });

    test('le récapitulatif nomme le choix à retirer', () {
      final product = Product(
        id: 'p1',
        name: 'Bol',
        shortDescription: '',
        description: '',
        categoryId: '',
        basePrice: 2500,
        imageAsset: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        configurable: true,
        modifierGroups: const [_sauce],
      );
      final controller = FoodBuilderController(
        product,
        initialItem: CartItem.fromBuilder(
          id: 'ci_1',
          product: product,
          variant: null,
          modifiers: const [
            SelectedModifier(
              groupId: 'sauce',
              groupTitle: 'Sauce',
              optionId: 'arachide',
              optionLabel: 'Arachide',
              priceDelta: 0,
            ),
          ],
          quantity: 1,
        ),
      );
      expect(controller.isComplete, isFalse);
      expect(
        controller.missingRequirements.single,
        contains('retire Arachide'),
      );
      // The option stays removable, which restores a valid composition.
      controller.toggle(_sauce, _sauce.options[2]);
      expect(controller.isComplete, isTrue);
    });
  });
}
