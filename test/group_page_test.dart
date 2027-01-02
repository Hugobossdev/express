import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/features/groups/share_group.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';

import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';

const _sauce = ModifierGroup(
  id: 'sauce',
  title: 'Ta sauce',
  selection: ModifierSelection.single,
  step: 1,
  min: 1,
  max: 1,
  options: [
    ModifierOption(id: 'tomate', label: 'Tomate'),
    ModifierOption(id: 'arachide', label: 'Arachide', priceDelta: 200),
  ],
);

/// Koffi organise, Awa et Moussa participent ; Moussa n'a rien choisi.
Map<String, dynamic> shared({
  bool owner = true,
  String status = 'OPEN',
  int version = 1,
  Map<String, dynamic>? awaLine,
}) => groupJson(
  owner: owner,
  status: status,
  version: version,
  members: [
    groupMember(
      'm1',
      'Koffi',
      owner: true,
      me: owner,
      done: true,
      lines: [groupLine('l1', mine: owner, note: owner ? 'sans piment' : null)],
    ),
    groupMember(
      'm2',
      'Awa',
      me: !owner,
      lines: [
        awaLine ??
            groupLine(
              'l2',
              product: 'Alloco poisson',
              price: 4200,
              note: 'bien cuit',
            ),
      ],
    ),
    groupMember('m3', 'Moussa'),
  ],
);

void main() {
  testWidgets(
    'chacun voit les personnes, leurs plats, leurs prix et le total commun',
    (tester) async {
      final bench = GroupBench(view: shared(owner: false));
      await bench.open(tester, '/groupe/g1');
      for (final text in ['Midi bureau', 'Garba royal', 'Alloco poisson']) {
        expect(find.textContaining(text), findsWidgets, reason: text);
      }
      expect(find.textContaining('Aujourd’hui 11:30'), findsOneWidget);
      for (final price in ['7 700 FCFA', '1 000 FCFA', '8 700 FCFA']) {
        expect(find.text(price), findsOneWidget, reason: price);
      }
      // Consignes : les siennes seulement. Code et gestion : l'organisateur seulement.
      expect(find.textContaining('bien cuit'), findsOneWidget);
      expect(find.textContaining('sans piment'), findsNothing);
      expect(find.textContaining('7KQM'), findsNothing);
      expect(find.byTooltip('Modifier Garba royal'), findsNothing);
      expect(find.byTooltip('Retirer Moussa'), findsNothing);
    },
  );

  testWidgets('lecteur d’écran : nom, état et sous-total en une phrase', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bench = GroupBench(view: shared());
    await bench.open(tester, '/groupe/g1');
    for (final label in [
      'Koffi (toi), terminé, 3 500 FCFA',
      'Awa, en cours, 4 200 FCFA',
      'Moussa, aucun plat, 0 FCFA',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }
    handle.dispose();
  });

  testWidgets(
    'menu : celui de la cuisine du groupe ; l’ajout ne touche pas le panier personnel',
    (tester) async {
      final bench = GroupBench(view: shared(owner: false))
        ..products = [
          dish('meal'),
          dish('far', name: 'Alloco du Plateau', kitchen: 'k2'),
          dish('cake', name: 'Gâteau choco', kitchen: 'k2', cake: true),
        ];
      bench.server.view['kitchen'] = {'id': 'k2', 'name': 'Cuisine Plateau'};
      await bench.open(tester, '/groupe/g1');
      await tapOn(tester, 'Ajouter un plat');
      expect(bench.location, '/groupe/g1/plats');
      expect(find.textContaining('Midi bureau'), findsWidgets);
      expect(find.byType(ProductListCard), findsOneWidget);
      await tapOn(tester, 'Alloco du Plateau');
      await tapOn(tester, 'Ajouter au groupe');
      final sent = bench.server.writes.single;
      expect(sent.url.path, endsWith('/group-orders/g1/lines'));
      expect((bench.body(0)['line'] as Map)['productId'], 'far');
      expect(find.textContaining('ajouté au groupe'), findsOneWidget);
      expect(bench.cart.items, isEmpty);
    },
  );

  testWidgets(
    'plat à composer : même constructeur, nom du groupe affiché, retour au menu',
    (tester) async {
      final bench = GroupBench(view: shared(owner: false))
        ..products = [
          dish('meal', choices: [_sauce]),
        ];
      await bench.open(tester, '/groupe/g1/plats');
      await tapOn(tester, 'Garba royal');
      expect(bench.location, '/groupe/g1/plat/meal');
      expect(find.textContaining('Midi bureau'), findsWidgets);
      expect(find.byTooltip('Mes compositions'), findsNothing);
      await tapOn(tester, 'Arachide');
      await tapOn(tester, 'Continuer');
      await tapOn(tester, 'Ajouter au groupe');
      final line = bench.body(0)['line'] as Map;
      expect(line['productId'], 'meal');
      expect(jsonEncode(line['modifiers']), contains('arachide'));
      expect(bench.location, '/groupe/g1/plats');
      expect(bench.cart.items, isEmpty);
    },
  );

  Future<GroupBench> editing(WidgetTester tester) async {
    final bench = GroupBench(
      view: shared(owner: false, awaLine: groupLine('l2')),
    );
    await bench.open(tester, '/groupe/g1');
    await tapOn(tester, find.byTooltip('Modifier Garba royal'));
    expect(bench.location, '/groupe/g1/plat/meal?ligne=l2');
    await tapOn(tester, find.bySemanticsLabel('Augmenter la quantité'));
    return bench;
  }

  testWidgets('modifier sa ligne : la version lue part avec les choix', (
    tester,
  ) async {
    final bench = await editing(tester);
    await tapOn(tester, 'Enregistrer la composition');
    final sent = bench.server.writes.single;
    expect(
      [sent.method, sent.url.path],
      ['PUT', '/api/v1/group-orders/g1/lines/l2'],
    );
    expect(
      [bench.body(0)['version'], (bench.body(0)['line'] as Map)['quantity']],
      [1, 2],
    );
    expect(bench.location, '/groupe/g1');
  });

  testWidgets(
    'ligne changée ailleurs : même après une relecture, la version de départ part, et le groupe est remontré',
    (tester) async {
      final bench = await editing(tester);
      final newer = shared(
        owner: false,
        version: 2,
        awaLine: groupLine('l2', quantity: 5)..['version'] = 2,
      );
      bench.server.view = newer;
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      bench.server.next.add(
        (_) => reply(
          'Ce plat a changé sur un autre appareil. Relis-le avant de recommencer.',
          409,
          'GROUP_LINE_CHANGED',
        ),
      );
      await tapOn(tester, 'Enregistrer la composition');
      expect(bench.body(0)['version'], 1);
      expect(
        find.textContaining('a changé sur un autre appareil'),
        findsOneWidget,
      );
      expect(bench.location, '/groupe/g1');
      expect(find.textContaining('5 ×'), findsOneWidget);
    },
  );

  testWidgets(
    'groupe verrouillé pendant une modification : refus expliqué, choix toujours là',
    (tester) async {
      final bench = await editing(tester);
      bench.server.next.add(
        (_) => reply(
          'L’organisateur a verrouillé le groupe.',
          409,
          'GROUP_LOCKED',
        ),
      );
      bench.server.view = shared(
        owner: false,
        status: 'LOCKED',
        version: 2,
        awaLine: groupLine('l2'),
      );
      await tapOn(tester, 'Enregistrer la composition');
      expect(find.textContaining('a verrouillé le groupe'), findsOneWidget);
      expect(bench.location, '/groupe/g1/plat/meal?ligne=l2');
      expect(
        tester.widget<QuantityStepper>(find.byType(QuantityStepper)).value,
        2,
      );
    },
  );

  testWidgets(
    'supprimer son plat, dire « J’ai terminé », puis revenir dessus',
    (tester) async {
      final bench = GroupBench(view: shared(owner: false));
      await bench.open(tester, '/groupe/g1');
      await tapOn(tester, 'J’ai terminé');
      expect(bench.body(0), {'done': true});
      bench.server.view = groupJson(
        owner: false,
        version: 2,
        members: [
          groupMember('m1', 'Koffi', owner: true),
          groupMember(
            'm2',
            'Awa',
            me: true,
            done: true,
            lines: [groupLine('l2')],
          ),
        ],
      );
      await bench.open(tester, '/groupe/g1');
      await tapOn(tester, 'Je n’ai pas terminé');
      expect(bench.body(1), {'done': false});
      await tapOn(tester, find.byTooltip('Supprimer Garba royal'));
      expect(bench.server.writes, hasLength(2));
      await tapOn(tester, 'Supprimer');
      expect(bench.server.writes.last.method, 'DELETE');
    },
  );

  testWidgets('quitter : les plats perdus sont nommés avant', (tester) async {
    final bench = GroupBench(view: shared(owner: false));
    await bench.open(tester, '/groupe/g1');
    await tapOn(tester, find.byTooltip('Options du groupe'));
    expect(find.text('Annuler le groupe'), findsNothing);
    await tapOn(tester, 'Quitter le groupe');
    expect(find.textContaining('Alloco poisson'), findsNWidgets(2));
    expect(bench.server.writes, isEmpty);
    await tapOn(tester, 'Quitter');
    expect(bench.server.writes.single.url.path, endsWith('/g1/leave'));
    expect(bench.location, AppRoutes.groups);
  });

  testWidgets('organisateur : retirer quelqu’un, avec ses plats', (
    tester,
  ) async {
    final bench = GroupBench(view: shared());
    await bench.open(tester, '/groupe/g1');
    expect(find.byTooltip('Retirer Koffi'), findsNothing);
    await tapOn(tester, find.byTooltip('Retirer Awa'));
    expect(find.textContaining('1 × Alloco poisson'), findsWidgets);
    await tapOn(tester, 'Retirer');
    expect(bench.server.writes.single.url.path, endsWith('/g1/members/m2'));
  });

  testWidgets(
    'organisateur : le plat d’un autre ne se supprime que s’il est devenu impossible',
    (tester) async {
      final bench = GroupBench(view: shared());
      await bench.open(tester, '/groupe/g1');
      expect(find.byTooltip('Supprimer Alloco poisson'), findsNothing);
      bench.server.view = shared(
        status: 'ADDS_CLOSED',
        version: 2,
        awaLine: groupLine(
          'l2',
          product: 'Alloco poisson',
          blocked: 'Ce plat est épuisé.',
        ),
      );
      await bench.open(tester, '/groupe/g1');
      expect(find.textContaining('Ce plat est épuisé.'), findsOneWidget);
      expect(find.byTooltip('Supprimer Garba royal'), findsNothing);
      await tapOn(tester, find.byTooltip('Supprimer Alloco poisson'));
      expect(find.textContaining('Awa'), findsWidgets);
      await tapOn(tester, 'Supprimer');
      expect(bench.server.writes.single.method, 'DELETE');
    },
  );

  testWidgets('prix changé et trop de plats pour un créneau : annoncés', (
    tester,
  ) async {
    final bench = GroupBench(
      view: shared(awaLine: groupLine('l2', price: 4200, was: 4000)),
    );
    bench.server.view.addAll({'portions': 30, 'slotPortions': 20});
    await bench.open(tester, '/groupe/g1');
    expect(find.textContaining('4 000 FCFA'), findsOneWidget);
    expect(find.textContaining('20 plats par créneau'), findsOneWidget);
  });

  testWidgets('organisateur : copier l’invitation, remplacer le code', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final bench = GroupBench(view: shared());
    await bench.open(tester, '/groupe/g1');
    expect(find.text('7KQM-4XPA'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    await tapOn(tester, 'Copier l’invitation');
    expect(
      copied,
      allOf(
        contains('#/groupe/rejoindre?code=7KQM4XPA'),
        contains('7KQM-4XPA'),
        contains('Midi bureau'),
      ),
    );
    await tapOn(tester, 'Remplacer le code');
    expect(
      find.textContaining('L’ancien code ne marchera plus'),
      findsOneWidget,
    );
    await tapOn(tester, 'Remplacer');
    expect(bench.server.writes.single.url.path, endsWith('/g1/code'));
  });

  test('WhatsApp : le texte entier est transmis ; sans adresse de site, le code suffit', () {
    final group = GroupOrder.fromJson(shared());
    expect(whatsAppInvitation(group).host, 'wa.me');
    expect(
      whatsAppInvitation(group).queryParameters['text'],
      invitationText(group),
    );
    final bare = GroupOrder.fromJson(shared()..['link'] = null);
    expect(
      invitationText(bare),
      allOf(
        contains('7KQM-4XPA'),
        isNot(contains('http')),
        isNot(contains('null')),
      ),
    );
  });

  testWidgets('organisateur : modifier n’envoie que ce qui change', (
    tester,
  ) async {
    final bench = GroupBench(view: shared());
    await bench.open(tester, '/groupe/g1');
    await tapOn(tester, find.byTooltip('Options du groupe'));
    expect(find.text('Quitter le groupe'), findsNothing);
    await tapOn(tester, 'Modifier le groupe');
    expect(bench.location, '/groupe/g1/modifier');
    await tester.enterText(
      find.widgetWithText(TextField, 'Nom du groupe'),
      'Midi du vendredi',
    );
    await tapOn(tester, 'Enregistrer');
    expect(bench.body(0), {'name': 'Midi du vendredi'});
    expect(bench.location, '/groupe/g1');

    await bench.open(tester, '/groupe/g1/modifier');
    expect(find.byType(SlotPicker), findsNothing);
    await tapOn(tester, 'Changer l’horaire');
    await tapOn(tester, 'Choisir un créneau');
    await tapOn(tester, find.byType(ChoiceChip));
    await tapOn(tester, 'Enregistrer');
    expect(bench.body(1).keys, ['requestedTime']);
  });

  testWidgets('changer son prénom ; annuler le groupe avec confirmation', (
    tester,
  ) async {
    final bench = GroupBench(view: shared());
    await bench.open(tester, '/groupe/g1');
    await tapOn(tester, find.byTooltip('Options du groupe'));
    await tapOn(tester, 'Changer mon prénom');
    await tester.enterText(find.widgetWithText(TextField, 'Prénom'), 'Kouassi');
    await tapOn(tester, 'Enregistrer');
    expect(bench.body(0), {'name': 'Kouassi'});
    await tapOn(tester, find.byTooltip('Options du groupe'));
    await tapOn(tester, 'Annuler le groupe');
    expect(bench.server.writes, hasLength(1));
    await tapOn(tester, 'Oui, annuler');
    expect(bench.server.writes.last.url.path, endsWith('/g1/cancel'));
  });

  testWidgets('accès perdu : le groupe disparaît, avec une sortie', (
    tester,
  ) async {
    final bench = GroupBench(view: shared(owner: false));
    await bench.open(tester, '/groupe/g1');
    bench.server.next.add((_) => reply('Groupe introuvable.', 404));
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('Groupe introuvable'), findsOneWidget);
    expect(find.textContaining('Garba royal'), findsNothing);
    await tapOn(tester, 'Mes groupes');
    expect(bench.location, AppRoutes.groups);
  });

  testWidgets(
    'hors ligne : dernier état gardé et signalé ; première lecture en panne : réessayer',
    (tester) async {
      final bench = GroupBench(view: shared(owner: false));
      await bench.open(tester, '/groupe/g1');
      bench.server.next.add((_) => reply('Panne', 503));
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.textContaining('Dernier état connu'), findsOneWidget);
      expect(find.textContaining('Garba royal'), findsOneWidget);

      final down = GroupBench(view: shared(owner: false));
      // La liste des groupes, puis ce groupe.
      down.server.next.addAll([
        for (var i = 0; i < 2; i++) (_) => reply('Panne', 503),
      ]);
      await down.open(tester, '/groupe/g1');
      await tapOn(tester, 'Réessayer');
      expect(find.textContaining('Garba royal'), findsOneWidget);
    },
  );

  testWidgets(
    'ajouts terminés : plus d’ajout, et l’écran dit pourquoi, même par un lien direct',
    (tester) async {
      final bench = GroupBench(
        view: shared(owner: false, status: 'ADDS_CLOSED'),
      );
      await bench.open(tester, '/groupe/g1');
      expect(find.text('Ajouter un plat'), findsNothing);
      expect(find.byTooltip('Modifier Alloco poisson'), findsNothing);
      expect(find.textContaining('L’heure limite est passée'), findsOneWidget);
      for (final location in ['/groupe/g1/plats', '/groupe/g1/plat/meal']) {
        await bench.open(tester, location);
        expect(
          find.text('Les ajouts sont terminés'),
          findsOneWidget,
          reason: location,
        );
      }
    },
  );

  testWidgets('320 px et texte à 200 %, prénoms longs : rien ne déborde', (
    tester,
  ) async {
    final view = groupJson(
      members: [
        groupMember(
          'm1',
          'Marie-Antoinette-Emmanuelle de la Côte 2',
          owner: true,
          me: true,
          lines: [
            groupLine(
              'l1',
              quantity: 12,
              note: 'sans piment du tout',
              blocked: 'Ce plat est épuisé.',
              was: 3000,
            ),
          ],
        ),
        groupMember(
          'm2',
          '👩🏾‍🍳👩🏾‍🍳👩🏾‍🍳👩🏾‍🍳',
          lines: [groupLine('l2', product: 'Alloco poisson braisé du chef')],
        ),
      ],
    );
    for (final location in [
      '/groupe/g1',
      '/groupe/g1/plats',
      '/groupe/g1/modifier',
      '/groupe/g1/plat/meal?ligne=l1',
    ]) {
      final bench = GroupBench(view: view);
      await bench.open(tester, location, size: const Size(320, 640), scale: 2);
      expect(tester.takeException(), isNull, reason: location);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$location, en bas');
    }
  });
}
