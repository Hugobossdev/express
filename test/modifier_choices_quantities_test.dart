import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/modifier_choices.dart';
import 'package:flutter_test/flutter_test.dart';

ModifierOption opt(String id, {int max = 1, bool def = false}) =>
    ModifierOption(id: id, label: id, maxQuantity: max, isDefault: def);

void main() {
  final garnish = ModifierGroup(
    id: 'garniture',
    title: 'Garniture',
    selection: ModifierSelection.multiple,
    min: 0,
    max: 3,
    step: 1,
    options: [opt('fromage', max: 3), opt('oignon')],
  );
  final meat = ModifierGroup(
    id: 'viande',
    title: 'Viande',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    options: [opt('boeuf'), opt('poulet')],
  );
  final cuisson = ModifierGroup(
    id: 'cuisson',
    title: 'Cuisson',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    visibleWhen: const ['boeuf'],
    options: [opt('saignant', def: true), opt('a_point')],
  );

  test('unit cap blocks increment', () {
    final c = ModifierChoices([garnish], initialQuantities: {'fromage': 2})
      ..selected['garniture'] = {'fromage', 'oignon'};
    expect(c.unitsIn('garniture'), 3);
    expect(c.canIncrement(garnish, garnish.options[0]), false);
  });

  test('option cap blocks increment', () {
    final g = ModifierGroup(
      id: 'g',
      title: 'g',
      selection: ModifierSelection.multiple,
      min: 0,
      max: 5,
      step: 1,
      options: [opt('a', max: 2)],
    );
    final c = ModifierChoices([g]);
    c.setQuantity(g, g.options[0], 2);
    expect(c.quantityOf('a'), 2);
    expect(c.canIncrement(g, g.options[0]), false);
    c.setQuantity(g, g.options[0], 0);
    expect(c.contains('g', 'a'), false);
    expect(c.quantities.containsKey('a'), false);
  });

  test('hidden group ignored by complete', () {
    final c = ModifierChoices([meat, cuisson])..toggle(meat, meat.options[1]);
    expect(c.visible(cuisson), false);
    expect(c.complete, true);
  });

  test('visible required group blocks complete', () {
    final c = ModifierChoices([meat, cuisson])..toggle(meat, meat.options[0]);
    expect(c.complete, false);
  });

  test('pruneHidden clears choices of hidden group', () {
    final c = ModifierChoices([meat, cuisson])
      ..toggle(meat, meat.options[0])
      ..toggle(cuisson, cuisson.options[0]);
    c.toggle(meat, meat.options[1]);
    expect(c.pruneHidden(), {'cuisson'});
    expect(c.inGroup('cuisson'), isEmpty);
  });

  test('defaults of conditional group apply only when visible', () {
    final hidden = ModifierChoices([meat, cuisson])
      ..toggle(meat, meat.options[1])
      ..applyDefaults();
    expect(hidden.inGroup('cuisson'), isEmpty);
    final shown = ModifierChoices([meat, cuisson])
      ..toggle(meat, meat.options[0])
      ..applyDefaults();
    expect(shown.inGroup('cuisson'), {'saignant'});
  });

  final cuissonB = ModifierGroup(
    id: 'cuisson',
    title: 'Cuisson',
    selection: ModifierSelection.single,
    min: 1,
    max: 1,
    step: 1,
    visibleWhen: const ['boeuf'],
    options: [opt('saignant'), opt('a_point', def: true)],
  );

  test('revealed group applies its non-first default', () {
    final c = ModifierChoices([meat, cuissonB])..applyDefaults();
    expect(c.inGroup('viande'), {'boeuf'});
    expect(c.inGroup('cuisson'), {'a_point'});
  });

  test('group listed before its trigger gets its defaults', () {
    final c = ModifierChoices([cuissonB, meat])..applyDefaults();
    expect(c.inGroup('cuisson'), {'a_point'});
  });

  test('setQuantity never throws when group is over max', () {
    final c = ModifierChoices(
      [garnish],
      initial: {
        'garniture': {'fromage', 'oignon'},
      },
      initialQuantities: {'fromage': 3, 'oignon': 2},
    );
    c.setQuantity(garnish, garnish.options[1], 2);
    expect(c.quantityOf('oignon'), 2);
  });
}
