import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/features/checkout/slot_picker.dart';
import 'package:miadounou/nav.dart';

import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';

Map<String, dynamic> summary(
  String id,
  String name, {
  String status = 'OPEN',
  bool owner = false,
}) => {
  'id': id,
  'name': name,
  'status': status,
  'role': owner ? 'OWNER' : 'MEMBER',
  'createdAt': '2027-01-01T09:00:00.000Z',
  'expiresAt': '2027-01-01T11:30:00.000Z',
  'deadlineLabel': 'Aujourd’hui 11:30',
  'slotLabel': null,
  'ownerName': 'Koffi',
  'memberCount': 3,
};

void main() {
  testWidgets('le lien ouvre l’invitation ; la connexion y ramène', (
    tester,
  ) async {
    final bench = GroupBench();
    const link = '/groupe/rejoindre?code=7KQM4XPA';
    await bench.open(tester, link, signedIn: false);
    expect(bench.location, AppRoutes.login);
    expect(bench.session.returnLocation, link);
    await bench.open(tester, AppRoutes.login);
    expect(bench.location, link);
    expect(find.text('Midi bureau'), findsOneWidget);
    expect(find.textContaining('Koffi'), findsWidgets);
    expect(find.textContaining('Cocody'), findsWidgets);
    expect(find.textContaining('Aujourd’hui 11:30'), findsOneWidget);
    expect(
      find.textContaining(
        'L’organisateur paie la commande. Les autres voient ton prénom, tes plats et leur prix.',
      ),
      findsOneWidget,
    );
    final sent = bench.server.writes.single;
    expect(
      [sent.url.path, sent.url.hasQuery, jsonDecode(sent.body)],
      [
        '/api/v1/group-orders/preview',
        false,
        {'code': '7KQM4XPA'},
      ],
    );
  });

  testWidgets(
    'code saisi avec tiret, espaces ou minuscules ; un code impossible n’est pas envoyé',
    (tester) async {
      final bench = GroupBench();
      await bench.open(tester, AppRoutes.groupJoin);
      final field = find.widgetWithText(TextField, 'Code d’invitation');
      await tester.enterText(field, '7KQM');
      await tapOn(tester, 'Continuer');
      expect(
        find.text('Le code compte 8 lettres et chiffres.'),
        findsOneWidget,
      );
      expect(bench.server.writes, isEmpty);
      await tester.enterText(field, ' 7kqm - 4xpa ');
      await tapOn(tester, 'Continuer');
      expect(bench.body(0), {'code': '7KQM4XPA'});
      expect(find.text('Rejoindre'), findsOneWidget);
    },
  );

  testWidgets(
    'prénom : proposé, obligatoire, 40 caractères au plus ; puis le groupe s’ouvre',
    (tester) async {
      final bench = GroupBench(view: groupJson(owner: false));
      await bench.open(tester, '/groupe/rejoindre?code=7KQM4XPA');
      final field = find.widgetWithText(TextField, 'Ton prénom');
      expect(tester.widget<TextField>(field).controller!.text, 'Client');
      for (final bad in ['   ', 'é' * 41]) {
        await tester.enterText(field, bad);
        await tapOn(tester, 'Rejoindre');
        expect(
          find.text('Indique un prénom de 1 à 40 caractères.'),
          findsOneWidget,
        );
      }
      expect(bench.server.writes, hasLength(1));
      await tester.enterText(field, ' Awa 🌶️ ');
      await tapOn(tester, 'Rejoindre');
      expect(bench.body(1), {'code': '7KQM4XPA', 'name': 'Awa 🌶️'});
      expect(bench.location, '/groupe/g1');
    },
  );

  testWidgets('déjà dans le groupe : on l’ouvre sans redemander de prénom', (
    tester,
  ) async {
    final bench = GroupBench()..preview['alreadyMember'] = true;
    await bench.open(tester, '/groupe/rejoindre?code=7KQM4XPA');
    expect(find.text('Ton prénom'), findsNothing);
    await tapOn(tester, 'Ouvrir le groupe');
    expect(bench.location, '/groupe/g1');
  });

  testWidgets('refus lisibles : code inconnu, groupe expiré, trop d’essais', (
    tester,
  ) async {
    for (final (status, code, said) in [
      (404, 'GROUP_CODE_INVALID', 'Ce code n’est pas valable.'),
      (410, 'GROUP_EXPIRED', 'Ce groupe a expiré.'),
      (
        429,
        'RATE_LIMITED',
        'Trop de tentatives. Patiente un instant puis réessaie.',
      ),
    ]) {
      final bench = GroupBench();
      bench.server.next.add((_) => reply(said, status, code));
      await bench.open(tester, '/groupe/rejoindre?code=7KQM4XPA');
      expect(find.text(said), findsOneWidget, reason: code);
      expect(find.text('Rejoindre'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'Code d’invitation'),
        findsOneWidget,
      );
    }
  });

  testWidgets(
    'créer depuis le panier : plats copiés, gâteau annoncé, panier intact',
    (tester) async {
      final meal = dish('meal'),
          cake = dish('cake', name: 'Gâteau choco', cake: true);
      final bench = GroupBench()..products = [meal, cake];
      await bench.open(
        tester,
        AppRoutes.cart,
        items: [cartLine(meal, quantity: 2), cartLine(cake)],
      );
      await tapOn(tester, 'Commander à plusieurs');
      expect(bench.location, AppRoutes.groupNew);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      expect(
        find.textContaining('Gâteau choco ne sera pas copié'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Ton panier personnel reste tel quel'),
        findsOneWidget,
      );
      await tapOn(tester, 'Créer le groupe');
      expect(find.text('Donne un nom de 1 à 60 caractères.'), findsOneWidget);
      expect(bench.server.writes, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nom du groupe'),
        'Midi bureau',
      );
      await tapOn(tester, 'Créer le groupe');
      final body = bench.body(0);
      expect({...body}..remove('items'), {
        'name': 'Midi bureau',
        'memberName': 'Client',
        'addressId': 'a1',
        'expiresInMinutes': 60,
      });
      expect(
        [
          for (final line in body['items'] as List)
            ((line as Map)['productId'], line['quantity']),
        ],
        [('meal', 2)],
      );
      expect(bench.location, '/groupe/g1');
      expect(
        [bench.cart.items.length, (await bench.personal.load()).length],
        [2, 2],
      );
    },
  );

  testWidgets(
    'une plage proposée part avec la création, sans toucher au créneau du panier',
    (tester) async {
      final bench = GroupBench();
      await bench.open(
        tester,
        AppRoutes.groupNew,
        items: [cartLine(dish('meal'))],
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Nom du groupe'),
        'Midi',
      );
      expect(
        find.textContaining('une proposition, pas une réservation'),
        findsOneWidget,
      );
      await tapOn(tester, 'Choisir un créneau');
      await tapOn(tester, find.byType(ChoiceChip));
      await tapOn(tester, 'Créer le groupe');
      expect(
        DateTime.parse(bench.body(0)['requestedTime'] as String).isUtc,
        isTrue,
      );
      expect(bench.cart.slot, isNull);
    },
  );

  testWidgets('sans plat à copier : dès que possible seulement, et pourquoi', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, AppRoutes.groupNew);
    expect(find.byType(SlotPicker), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(
      find.textContaining('Tu pourras proposer une heure dans « Modifier »'),
      findsOneWidget,
    );
  });

  testWidgets(
    'création sans réponse : la même demande repart, rien ne change entre les deux',
    (tester) async {
      final bench = GroupBench();
      await bench.open(tester, AppRoutes.groupNew);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nom du groupe'),
        'Midi',
      );
      bench.server.next.add((_) => throw http.ClientException('coupé'));
      await tapOn(tester, 'Créer le groupe');
      expect(find.textContaining('sans créer de doublon'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Midi'))
            .enabled,
        isFalse,
      );
      await tapOn(tester, 'Vérifier l’envoi');
      final [first, second] = bench.server.writes;
      expect(
        [second.body, second.headers['idempotency-key']],
        [first.body, first.headers['idempotency-key']],
      );
      expect(bench.location, '/groupe/g1');
    },
  );

  testWidgets('réglage désactivé : aucune entrée, sauf les groupes en cours', (
    tester,
  ) async {
    final bench = GroupBench()..enabled = false;
    await bench.open(tester, AppRoutes.cart);
    expect(find.text('Ton panier est vide'), findsOneWidget);
    for (final text in ['Commander à plusieurs', 'J’ai un code']) {
      expect(find.text(text), findsNothing);
    }
    await bench.open(tester, AppRoutes.account);
    expect(find.text('Mes groupes'), findsNothing);
    bench.groups = [summary('g1', 'Midi bureau')];
    await bench.open(tester, AppRoutes.cart);
    expect(find.text('Midi bureau'), findsOneWidget);
    expect(find.text('Commander à plusieurs'), findsNothing);
  });

  testWidgets(
    'panier : groupes en cours en haut, les autres dans « Mes groupes »',
    (tester) async {
      final bench = GroupBench()
        ..groups = [
          summary('g1', 'Midi bureau', owner: true),
          summary('g2', 'Anniversaire', status: 'ORDERED'),
          summary('g3', 'Vendredi', status: 'EXPIRED'),
        ];
      await bench.open(tester, AppRoutes.cart, items: [cartLine(dish('meal'))]);
      expect(
        [
          find.text('Midi bureau').evaluate().length,
          find.text('Anniversaire').evaluate().length,
        ],
        [1, 0],
      );
      await tapOn(tester, 'J’ai un code');
      expect(bench.location, AppRoutes.groupJoin);
      await bench.open(tester, AppRoutes.account);
      await tapOn(tester, 'Mes groupes');
      expect(bench.location, AppRoutes.groups);
      for (final text in [
        'Midi bureau',
        'Anniversaire',
        'Vendredi',
        'En cours',
        'Terminés',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('Expiré'), findsOneWidget);
      await tapOn(tester, 'Anniversaire');
      expect(bench.location, '/groupe/g2');
    },
  );

  testWidgets('« Mes groupes » : vide, panne puis nouvel essai', (
    tester,
  ) async {
    final bench = GroupBench();
    bench.server.next.add((_) => reply('Panne', 503));
    await bench.open(tester, AppRoutes.groups);
    expect(find.text('Groupes indisponibles'), findsOneWidget);
    await tapOn(tester, 'Réessayer');
    expect(find.text('Aucun groupe'), findsOneWidget);
  });

  test('un groupe commandé ou inconnu n’est plus « en cours »', () {
    expect(
      [
        for (final s in GroupStatus.values)
          if (s.ongoing) s,
      ],
      [
        GroupStatus.open,
        GroupStatus.addsClosed,
        GroupStatus.locked,
        GroupStatus.awaitingPayment,
      ],
    );
  });

  testWidgets('320 px et texte à 200 % : rien ne déborde', (tester) async {
    final bench = GroupBench()
      ..groups = [
        summary(
          'g1',
          'Le déjeuner de toute l’équipe du bureau de Cocody',
          owner: true,
        ),
        summary('g3', 'Vendredi', status: 'EXPIRED'),
      ];
    for (final location in [
      AppRoutes.cart,
      AppRoutes.groups,
      AppRoutes.groupNew,
      AppRoutes.groupJoin,
      '/groupe/rejoindre?code=7KQM4XPA',
    ]) {
      await bench.open(
        tester,
        location,
        size: const Size(320, 640),
        scale: 2,
        items: [cartLine(dish('meal'))],
      );
      expect(tester.takeException(), isNull, reason: location);
      final scroll = find.byType(Scrollable).evaluate().isEmpty
          ? null
          : find.byType(Scrollable).last;
      if (scroll != null) await tester.drag(scroll, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$location, en bas');
    }
  });

  testWidgets('une lecture ratée ne fait pas disparaître les groupes', (
    tester,
  ) async {
    for (final (page, full) in [
      (AppRoutes.cart, false),
      (AppRoutes.cart, true),
      (AppRoutes.account, false),
    ]) {
      final bench = GroupBench()..groups = [summary('g1', 'Midi bureau')];
      bench.server.next.add((_) => reply('Panne', 503));
      await bench.open(tester, page, items: [if (full) cartLine(dish('meal'))]);
      if (page == AppRoutes.account) {
        await tapOn(tester, 'Mes groupes');
      } else {
        expect(find.text('Midi bureau'), findsNothing);
        await tapOn(tester, 'Réessayer');
      }
      expect(find.text('Midi bureau'), findsOneWidget, reason: '$page $full');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
