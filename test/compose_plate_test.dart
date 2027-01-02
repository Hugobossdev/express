// « Compose ton plat » : Express applique les règles du serveur sur la même assiette d'exemple.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';

import 'catalog_builder_fixes_test.dart' show ImmediatePrices;
import 'fixtures/compose_plate.dart';
import 'fixtures/mock_repositories.dart';

FoodBuilderController _builder([Map<String, dynamic> options = plateChoices]) =>
    FoodBuilderController(plateProduct())..compose(options);

void main() {
  test('l’exemple est le même octet pour octet que celui du serveur', () {
    final sum = Process.runSync('sha256sum', [plateFile.path]).stdout as String;
    expect(
      sum.split(' ').first,
      '03d49d68db7c8f751b67cb23f303792f1203ab9344631b6e967543dc77c29baf',
      reason: 'Recopier le fichier du backend et mettre à jour cette empreinte dans les deux dépôts.',
    );
  });

  group('mêmes résultats que le serveur', () {
    for (final c in (plate['cases'] as List).cast<Map<String, dynamic>>()) {
      test(c['name'], () {
        final b = _builder(c['options']);
        for (final id in c['removals']) {
          b.toggleRemoval(id);
        }
        b.setQuantity(c['quantity']);
        expect(b.isComplete, isTrue, reason: b.missingRequirements.join());
        expect(b.unitPrice, c['unitPrice']);
        expect(b.totalPrice, c['lineTotal']);
        expect(b.allergens.toSet(), {...(c['allergens'] as List)});
        expect(b.servings.map((s) => s.text), c['servings']);
        expect(b.prepMinutes, c['prepMinutes']);
      });
    }
    for (final c
        in (plate['refused'] as List).cast<Map<String, dynamic>>().where(
          (c) => c['name'] != 'option inconnue',
        )) {
      test('refusé : ${c['name']}', () {
        final b = _builder();
        b.compose(c['options']);
        final asked = (c['options'] as Map).cast<String, int>();
        final kept = {
          for (final m in b.selectedModifiers) m.optionId: m.quantity,
        };
        // Soit le choix reste impossible à faire, soit la composition est incomplète.
        expect(
          b.isComplete && asked.entries.every((e) => kept[e.key] == e.value),
          isFalse,
        );
      });
    }
  });

  test(
    'une sauce conditionnelle masquée ne laisse aucun résidu, et s’annule',
    () {
      final b = _builder({
        'attieke': 1,
        'normale': 1,
        'poisson': 1,
        'moutarde': 1,
      });
      expect(b.allergens, contains('Moutarde'));
      b.pick('poulet');
      expect(b.allSelectedOptionIds, isNot(contains('moutarde')));
      expect(b.unitPrice, 2000);
      expect(b.allergens, isNot(contains('Moutarde')));
      expect(b.buildCartItem().summaryLine, isNot(contains('moutarde')));
      expect(b.clearedNotice, contains('Sauce moutarde'));
      expect(b.canUndoClear, isTrue);
      b.undoClear();
      expect(b.allSelectedOptionIds, containsAll(['poisson', 'moutarde']));
      expect(b.unitPrice, 2350);
      expect(b.canUndoClear, isFalse);
    },
  );

  test('un choix retiré par le client ne revient jamais tout seul', () {
    final product = plateProduct((json) {
      optionJson(json, 'moutarde')['isDefault'] = true;
    });
    final b = FoodBuilderController(product)
      ..compose({'attieke': 1, 'normale': 1, 'poisson': 1});
    expect(
      b.allSelectedOptionIds,
      contains('moutarde'),
      reason: 'proposée par défaut la première fois',
    );
    b.pick('moutarde', 0);
    b.pick('poulet');
    b.pick('poisson');
    expect(b.allSelectedOptionIds, isNot(contains('moutarde')));
  });

  group('piment, retraits et préférences', () {
    test(
      'le piment de la recette masque le sélecteur générique selon son rôle',
      () {
        expect(_builder().genericSpiceAllowed, isFalse);
        final plain = plateProduct(
          (json) => (json['modifierGroups'] as List).removeWhere(
            (g) => g['id'] == 'force',
          ),
        );
        expect(FoodBuilderController(plain).genericSpiceAllowed, isTrue);
      },
    );

    test('« Sans oignon » est un retrait quand la cuisine le permet, sinon rien n’est promis', () {
      final b = _builder();
      expect(b.preferenceOptions, isNot(contains('Sans oignon')));
      CartItem saved(List<String> tags) => CartItem.fromJson({
        ...b.buildCartItem().toJson(),
        'preferences': {'spiceLevel': null, 'tags': tags, 'instructions': ''},
      });
      final reopened = FoodBuilderController(
        plateProduct(),
        savedItem: saved(['Sans oignon', 'Peu de sel']),
      );
      expect(reopened.removals, {'oignon_cru'});
      expect(reopened.preferences, {'Peu de sel'});
      final cooked = FoodBuilderController(
        plateProduct((json) => json['removableIngredients'] = []),
        savedItem: saved(['Sans oignon']),
      );
      expect(cooked.removals, isEmpty);
      expect(cooked.instructionWarnings.single, contains('oignon'));
      expect(
        cooked.preferenceOptions,
        contains('Sans oignon'),
        reason: 'visible pour pouvoir l’enlever',
      );
    });

    test('une consigne impossible est signalée avant de confirmer', () {
      final b = _builder()..togglePreference('Sauce à part');
      expect(b.instructionWarnings.single, contains('sauce'));
      b.pick('arachide');
      expect(b.instructionWarnings, isEmpty);
      b.setInstructions('sans oignon et double poulet svp');
      expect(b.instructionWarnings, hasLength(2));
      expect(b.instructionWarnings.first, contains('Retirer'));
      expect(b.instructionWarnings.last, contains('supplément'));
      expect(b.unitPrice, 2300, reason: 'une note n’ajoute rien');
    });
  });

  test(
    'rupture : les remplaçants réels, leur écart de prix, et rien sans accord',
    () {
      final item = _builder({...plateChoices, 'arachide': 1}).buildCartItem();
      final b = FoodBuilderController(
        plateProduct((json) => optionJson(json, 'poulet')['available'] = false),
        initialItem: item,
      );
      final (group, chicken) = b.option('poulet');
      expect(b.isComplete, isFalse);
      expect(
        b.allSelectedOptionIds,
        contains('poulet'),
        reason: 'rien n’est remplacé d’office',
      );
      final offers = b.replacementsFor(group, chicken);
      expect(offers.map((o) => (o.option.id, o.difference)), [
        ('poisson', 200),
      ]);
      b.replace(group, chicken, offers.single.option);
      expect(
        b.allSelectedOptionIds,
        containsAll(['mixte', 'crudites', 'arachide', 'poisson']),
      );
      expect(b.isComplete, isTrue);
    },
  );

  group('panier', () {
    Future<CartController> cart() async {
      final cart = CartController(
        cart: MockCartRepository(),
        pricing: ImmediatePrices(),
      );
      await cart.init();
      return cart;
    }

    test('la ligne composée garde l’offre commune aux cuisines', () {
      expect(_builder().buildCartItem().offerId, 'offer');
    });

    test('portions et rôles suivent la ligne, aller et retour JSON', () {
      final item = _builder(
        {...plateChoices, 'grande': 1, 'normale': 0}..remove('normale'),
      ).buildCartItem();
      final back = CartItem.fromJson(item.toJson());
      expect(back.servings.map((s) => s.text), contains('225 g Alloco'));
      expect(back.modifiers.first.role, 'base');
    });

    test('deux assiettes identiques se regroupent ; la moindre différence les sépare', () async {
      final c = await cart();
      CartItem line(String id, FoodBuilderController b) =>
          CartItem.fromJson({...b.buildCartItem().toJson(), 'id': id});
      await c.addItem(line('a', _builder()));
      await c.addItem(line('b', _builder()));
      expect(c.items.single.quantity, 2);
      expect(c.items.single.id, 'a');
      expect(c.items.single.lineTotal, 4400);
      final variants = {
        'sans crudités': _builder({...plateChoices}..remove('crudites')),
        'retrait': _builder()..toggleRemoval('oignon_cru'),
        'un œuf': _builder({...plateChoices, 'oeuf': 1}),
        'deux œufs': _builder({...plateChoices, 'oeuf': 2}),
        'consigne': _builder()..setInstructions('bien chaud'),
        'préférence': _builder()..togglePreference('Peu de sel'),
      };
      for (final e in variants.entries) {
        await c.addItem(line(e.key, e.value));
      }
      expect(c.items, hasLength(1 + variants.length));
      expect(
        c.items.first.quantity,
        2,
        reason: 'la première assiette reste intacte',
      );
    });

    test('au-delà de 20 assiettes, une seconde ligne', () async {
      final c = await cart();
      await c.addItem(
        CartItem.fromJson({
          ...(_builder()..setQuantity(15)).buildCartItem().toJson(),
          'id': 'a',
        }),
      );
      await c.addItem(
        CartItem.fromJson({
          ...(_builder()..setQuantity(6)).buildCartItem().toJson(),
          'id': 'b',
        }),
      );
      expect(c.items.map((i) => i.quantity), [15, 6]);
    });

    test('dupliquer et modifier laisse la première assiette intacte', () async {
      final c = await cart();
      await c.addItem((_builder()..setQuantity(3)).buildCartItem());
      final copy =
          FoodBuilderController(plateProduct(), savedItem: c.items.single)
            ..setQuantity(1)
            ..pick('crudites', 0);
      await c.addItem(copy.buildCartItem());
      expect(c.items.map((i) => (i.quantity, i.unitPrice)), [
        (3, 2200),
        (1, 2000),
      ]);
    });
  });
}
