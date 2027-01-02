import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_router.dart';
import 'package:miadounou/features/meals/add_to_week.dart';
import 'package:miadounou/nav.dart';

import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';
import 'fixtures/meal_server.dart';
import 'fixtures/mock_repositories.dart';

const week = AppRoutes.mealWeek, edit = AppRoutes.mealEdit;
String editing(String id) => '$edit?serie=$id&semaine=$monday';

/// Choisit dans le menu d'un repas.
Future<void> act(WidgetTester tester, String name, String action) async {
  await tapOn(tester, find.byTooltip('Actions pour $name'));
  await tester.tap(find.text(action).last);
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Retour').last);
  await tester.pumpAndSettle();
}

Future<void> pick(WidgetTester tester, String field, String value) async {
  await tapOn(
    tester,
    find.widgetWithText(DropdownButtonFormField<String>, field),
  );
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}

void main() {
  List<http.Request> sent(GroupBench bench) => bench.server.writes;
  Map<String, dynamic> lastBody(GroupBench bench) =>
      jsonDecode(sent(bench).last.body) as Map<String, dynamic>;

  testWidgets('la semaine : états écrits, raisons, estimation et couverture', (
    tester,
  ) async {
    final bench = GroupBench()
      ..meals.week = weekJson(
        total: 7500,
        covered: 7000,
        meals: [
          mealJson('s1', date: monday, covered: 3500),
          mealJson(
            's2',
            name: 'Mercredi',
            state: 'TO_CONFIRM',
            reason: 'Le garba est épuisé.',
            total: null,
          ),
          mealJson('s3', name: 'Dîner', state: 'SKIPPED'),
          mealJson('s4', name: 'Brunch', state: 'SUSPENDED'),
          mealJson(
            's5',
            name: 'Livré',
            state: 'ORDERED',
            order: {
              'id': 'o1',
              'status': 'CONFIRMED',
              'paymentStatus': 'PAID',
              'total': 4500,
            },
          ),
          mealJson('s6', name: 'Hier', state: 'PAST'),
          mealJson('s7', name: 'Nouveauté', state: 'AUTRE'),
        ],
      );
    await bench.open(tester, week);
    expect(find.text('4 – 10 janvier'), findsOneWidget);
    expect(find.text('Aujourd’hui, lundi 4 janvier'), findsOneWidget);
    expect(find.text('Mercredi 6 janvier'), findsOneWidget);
    for (final state in [
      'Prévu',
      'À confirmer',
      'Sauté',
      'Suspendu',
      'Commandé',
      'Passé',
      'État non reconnu',
    ]) {
      expect(find.text(state), findsOneWidget, reason: state);
    }
    expect(find.text('Le garba est épuisé.'), findsOneWidget);
    expect(find.textContaining('12:00 – 12:30 · Bureau'), findsWidgets);
    expect(find.textContaining('Estimation : 4 500 FCFA'), findsWidgets);
    expect(find.text('Estimation de la semaine'), findsOneWidget);
    expect(find.text('7 500 FCFA'), findsOneWidget);
    expect(find.text('Couvert par l’abonnement'), findsOneWidget);
    expect(find.text('- 7 000 FCFA'), findsOneWidget);
    expect(sent(bench), isEmpty);
  });

  testWidgets('changer de semaine, et s’arrêter aux bornes du serveur', (
    tester,
  ) async {
    final bench = GroupBench()..meals.week = weekJson(previous: null);
    await bench.open(tester, week);
    Finder arrow(String name) =>
        find.byWidgetPredicate((w) => w is IconButton && w.tooltip == name);
    expect(
      tester.widget<IconButton>(arrow('Semaine précédente')).onPressed,
      isNull,
    );
    await tapOn(tester, arrow('Semaine suivante'));
    expect(bench.server.reads.last.url.queryParameters['start'], nextMonday);
    expect(find.text('11 – 17 janvier'), findsOneWidget);
    await tapOn(tester, 'Revenir à cette semaine');
    expect(find.text('4 – 10 janvier'), findsOneWidget);
  });

  testWidgets(
    'option fermée : ni entrée, ni ajout ; adresse directe expliquée',
    (tester) async {
      final bench = GroupBench()..meals.week = weekJson(enabled: false);
      await bench.open(tester, AppRoutes.account);
      expect(find.text('Ma semaine'), findsNothing);
      await bench.open(tester, week);
      expect(find.text('Planning fermé'), findsOneWidget);
      expect(find.text('Ajouter un repas'), findsNothing);
      bench.meals.week = weekJson();
      await bench.open(tester, AppRoutes.account);
      await tapOn(tester, 'Ma semaine');
      expect(bench.location, week);
      expect(find.text('Aucun repas cette semaine'), findsOneWidget);
    },
  );

  testWidgets('hors ligne : message, puis « Réessayer »', (tester) async {
    final bench = GroupBench();
    bench.server.next.addAll([
      for (var i = 0; i < 8; i++)
        (_) => throw http.ClientException('hors ligne'),
    ]);
    await bench.open(tester, week);
    expect(find.text('Semaine indisponible'), findsOneWidget);
    bench.server.next.clear();
    await tapOn(tester, 'Réessayer');
    expect(find.text('Aucun repas cette semaine'), findsOneWidget);
  });

  testWidgets('nouveau repas : plat, adresse, heure ; le panier ne bouge pas', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, week);
    await tapOn(tester, 'Ajouter un repas');
    await tapOn(tester, 'Enregistrer');
    expect(find.text('Ajoute au moins un plat.'), findsOneWidget);
    await tapOn(tester, 'Ajouter un plat');
    await tapOn(tester, 'Garba royal');
    await tapOn(tester, 'Ajouter au repas');
    await back(tester);
    expect(find.text('1 × Garba royal'), findsOneWidget);
    await tapOn(tester, 'Enregistrer');
    expect(find.text('Choisis une heure.'), findsOneWidget);
    expect(sent(bench), isEmpty);
    await pick(tester, 'Heure', '12:30 – 13:00');
    await tapOn(tester, 'Chaque semaine');
    await tapOn(tester, 'Enregistrer');
    final body = lastBody(bench);
    expect(sent(bench).single.method, 'POST');
    expect(sent(bench).single.url.path, '/api/v1/schedules');
    expect(
      [body['date'], body['time'], body['addressId'], body['weekly']],
      [monday, '12:30', 'a1', true],
    );
    final line = (body['items'] as List).single as Map;
    expect([line['productId'], line['quantity']], ['meal', 1]);
    expect(line.containsKey('id'), isFalse);
    expect(bench.location, week);
    expect(bench.cart.items, isEmpty);
  });

  testWidgets('cuisine fermée ce jour-là : aucune heure inventée', (
    tester,
  ) async {
    final bench = GroupBench()..meals.times = [];
    await bench.open(tester, edit);
    expect(
      find.text('La cuisine est fermée ce jour-là. Choisis un autre jour.'),
      findsOneWidget,
    );
  });

  testWidgets('réponse perdue : la même demande repart, sans doublon', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, edit);
    await tapOn(tester, 'Ajouter un plat');
    await tapOn(tester, 'Garba royal');
    await tapOn(tester, 'Ajouter au repas');
    await back(tester);
    await pick(tester, 'Heure', '12:00 – 12:30');
    bench.server.next.add((_) => throw http.ClientException('coupé'));
    await tapOn(tester, 'Enregistrer');
    expect(find.textContaining('sans créer de doublon'), findsOneWidget);
    await tapOn(tester, 'Vérifier l’envoi');
    final posts = sent(bench);
    expect(posts, hasLength(2));
    expect(posts.first.body, posts.last.body);
    expect(
      posts.first.headers['idempotency-key'],
      posts.last.headers['idempotency-key'],
    );
    expect(bench.location, week);
  });

  testWidgets('« Seulement cette semaine » n’envoie que ce qui change', (
    tester,
  ) async {
    final bench = GroupBench()..meals.week = weekJson(meals: [mealJson('s1')]);
    await bench.open(tester, week);
    await act(tester, 'Déjeuner au bureau', 'Modifier');
    expect(bench.location, editing('s1'));
    await pick(tester, 'Jour', 'Jeudi 7 janvier');
    await pick(tester, 'Heure', '19:00 – 19:30');
    await tapOn(tester, 'Enregistrer');
    expect(sent(bench).single.method, 'PUT');
    expect(sent(bench).single.url.path, '/api/v1/schedules/s1/weeks/$monday');
    expect(lastBody(bench), {
      'weekVersion': 0,
      'date': '2027-01-07',
      'time': '19:00',
    });
  });

  testWidgets('« Toutes les semaines » change le jour de la série', (
    tester,
  ) async {
    final bench = GroupBench()..meals.week = weekJson(meals: [mealJson('s1')]);
    await bench.open(tester, editing('s1'));
    await tapOn(tester, 'Toutes les semaines');
    await pick(tester, 'Jour', 'Chaque jeudi');
    await tapOn(tester, 'Enregistrer');
    expect(sent(bench).single.method, 'PATCH');
    expect(lastBody(bench), {'version': 3, 'dayOfWeek': 4});
  });

  testWidgets('repas changé ailleurs : refus expliqué, semaine relue', (
    tester,
  ) async {
    final bench = GroupBench()..meals.week = weekJson(meals: [mealJson('s1')]);
    await bench.open(tester, editing('s1'));
    await pick(tester, 'Heure', '19:00 – 19:30');
    bench.meals.week = weekJson(
      meals: [mealJson('s1', time: '12:30', version: 4)],
    );
    bench.server.next.add(
      (_) => reply(
        'Ce repas a changé sur un autre appareil.',
        409,
        'MEAL_CHANGED',
      ),
    );
    await tapOn(tester, 'Enregistrer');
    expect(
      find.text('Ce repas a changé sur un autre appareil.'),
      findsOneWidget,
    );
    await tapOn(tester, 'Revoir la semaine');
    expect(bench.location, week);
    expect(find.textContaining('12:30 – 13:00'), findsOneWidget);
  });

  testWidgets('sauter, rétablir, suspendre, reprendre et supprimer', (
    tester,
  ) async {
    final bench = GroupBench()
      ..meals.week = weekJson(
        meals: [
          mealJson('s1', name: 'Midi'),
          mealJson('s2', name: 'Soir', state: 'SKIPPED', weekVersion: 1),
          mealJson('s3', name: 'Brunch', state: 'SUSPENDED'),
        ],
      );
    await bench.open(tester, week);
    await act(tester, 'Midi', 'Sauter cette semaine');
    expect(lastBody(bench), {'weekVersion': 0, 'skipped': true});
    await act(tester, 'Soir', 'Rétablir cette semaine');
    expect(lastBody(bench), {'weekVersion': 1, 'skipped': false});
    await act(tester, 'Midi', 'Suspendre');
    expect(lastBody(bench), {'version': 3, 'enabled': false});
    await act(tester, 'Brunch', 'Reprendre');
    expect(lastBody(bench), {'version': 3, 'enabled': true});
    await act(tester, 'Midi', 'Supprimer');
    await tapOn(tester, 'Annuler');
    expect(sent(bench), hasLength(4));
    await act(tester, 'Midi', 'Supprimer');
    await tester.tap(find.text('Supprimer').last);
    await tester.pumpAndSettle();
    expect(sent(bench).last.method, 'DELETE');
    expect(sent(bench).last.url.path, '/api/v1/schedules/s1');
  });

  testWidgets('copier : l’aperçu d’abord, l’ajout ensuite', (tester) async {
    Map<String, dynamic> copy(String name, String result) => {
      'scheduleId': name,
      'name': name,
      'date': '2027-01-13',
      'time': '12:00',
      'result': result,
    };
    final bench = GroupBench()
      ..meals.week = weekJson(meals: [mealJson('s1')])
      ..meals.copied = [
        copy('Midi', 'ADDED'),
        copy('Soir', 'IDENTICAL'),
        copy('Ancien', 'INCOMPLETE'),
        copy('Dimanche', 'CLOSED'),
      ];
    await bench.open(tester, week);
    await tapOn(tester, 'Copier cette semaine');
    expect(lastBody(bench), {
      'from': monday,
      'to': nextMonday,
      'scope': 'WEEK',
      'preview': true,
    });
    expect(find.textContaining('Déjà prévu'), findsOneWidget);
    expect(find.textContaining('À compléter avant de copier'), findsOneWidget);
    expect(find.textContaining('Cuisine fermée à cette heure'), findsOneWidget);
    await tapOn(tester, 'Ajouter 1 repas');
    expect(lastBody(bench)['preview'], isFalse);
    expect(find.text('11 – 17 janvier'), findsOneWidget);
    expect(find.text('1 repas ajouté.'), findsOneWidget);
  });

  testWidgets('copier un jour part de ce jour', (tester) async {
    final bench = GroupBench()..meals.week = weekJson(meals: [mealJson('s1')]);
    await bench.open(tester, week);
    await tapOn(tester, find.byTooltip('Copier mercredi 6 janvier'));
    expect(lastBody(bench), {
      'from': wednesday,
      'to': '2027-01-07',
      'scope': 'DAY',
      'preview': true,
    });
    expect(find.text('Rien à ajouter'), findsOneWidget);
  });

  testWidgets('un plat à options se compose, puis se modifie', (tester) async {
    final bench = GroupBench()
      ..products = [
        dish(
          'meal',
          choices: const [
            ModifierGroup(
              id: 'sauce',
              title: 'Sauce',
              selection: ModifierSelection.single,
              min: 1,
              max: 1,
              step: 1,
              options: [
                ModifierOption(id: 'arachide', label: 'Arachide'),
                ModifierOption(id: 'graine', label: 'Graine'),
              ],
            ),
          ],
        ),
      ];
    await bench.open(tester, edit);
    await tapOn(tester, 'Ajouter un plat');
    await tapOn(tester, 'Garba royal');
    await tapOn(tester, 'Graine');
    await tapOn(tester, 'Continuer');
    await tapOn(tester, 'Ajouter au repas');
    await back(tester);
    expect(find.textContaining('Graine'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Modifier Garba royal'));
    await tapOn(tester, find.bySemanticsLabel('Augmenter la quantité'));
    await tapOn(tester, 'Continuer');
    await tapOn(tester, 'Enregistrer la composition');
    expect(bench.location, edit);
    expect(find.text('2 × Garba royal'), findsOneWidget);
    expect(find.textContaining('Graine'), findsOneWidget);
    expect(bench.cart.items, isEmpty);
    expect(sent(bench), isEmpty);
  });

  testWidgets('des plats déjà choisis arrivent dans un nouveau repas', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, week);
    addToWeek(tester.element(find.byType(Scaffold).first), [
      cartLine(dish('meal'), quantity: 2),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('2 × Garba royal'), findsOneWidget);
    await pick(tester, 'Heure', '12:00 – 12:30');
    await tapOn(tester, 'Enregistrer');
    expect(((lastBody(bench)['items'] as List).single as Map)['quantity'], 2);
    await tapOn(tester, 'Ajouter un repas');
    expect(find.text('2 × Garba royal'), findsNothing);
  });

  testWidgets('écran des plats ouvert sans repas en cours : retour expliqué', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, '$edit/plats');
    expect(find.text('Repas non enregistré'), findsOneWidget);
    await tapOn(tester, 'Ma semaine');
    expect(bench.location, week);
  });

  testWidgets('le rappel ouvre la semaine', (tester) async {
    final bench = GroupBench();
    await bench.open(tester, AppRoutes.account);
    NotificationRouter(bench.router).open(
      const ParsedNotification(
        title: '',
        body: '',
        event: 'MEALS_REMINDER',
        action: 'OPEN_MEALS',
        data: {},
      ),
    );
    await tester.pumpAndSettle();
    expect(bench.location, week);
  });

  testWidgets('sans connexion : la page revient après l’identification', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, week, signedIn: false);
    expect(bench.location, AppRoutes.login);
    expect(bench.session.returnLocation, week);
  });

  testWidgets('petit écran et grand texte ; lecture d’écran', (tester) async {
    final handle = tester.ensureSemantics();
    final bench = GroupBench()
      ..meals.week = weekJson(
        total: 4500,
        covered: 3500,
        meals: [
          mealJson(
            's1',
            name: 'Déjeuner de toute l’équipe au bureau',
            state: 'TO_CONFIRM',
            reason: 'Cette adresse n’est plus desservie. Choisis-en une autre.',
          ),
        ],
      );
    for (final page in [week, editing('s1')]) {
      await bench.open(tester, page, size: const Size(320, 640), scale: 2);
      expect(tester.takeException(), isNull, reason: page);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: page);
    }
    await bench.open(tester, week);
    expect(
      find.bySemanticsLabel(
        RegExp(r'Déjeuner de toute l’équipe[\s\S]*À confirmer'),
      ),
      findsWidgets,
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('une commande passée se reprend dans la semaine', (tester) async {
    final bench = GroupBench()..orders = _PastOrders();
    await bench.open(tester, '${AppRoutes.orderDetail}/o1');
    await tapOn(tester, 'Ajouter à ma semaine');
    expect(find.text('2 × Garba royal'), findsOneWidget);
    expect(find.textContaining('Attiéké'), findsNothing);
    bench.meals.week = weekJson(enabled: false);
    await bench.open(tester, '${AppRoutes.orderDetail}/o1');
    expect(find.text('Ajouter à ma semaine'), findsNothing);
  });

  testWidgets('une composition enregistrée aussi', (tester) async {
    final bench = GroupBench()
      ..compositions = [
        {
          'id': 'c1',
          'name': 'Mon garba',
          'version': 1,
          'createdAt': '2027-01-01T09:00:00.000Z',
          'updatedAt': '2027-01-01T09:00:00.000Z',
          'line': mealLineJson(quantity: 3),
        },
      ];
    await bench.open(tester, AppRoutes.compositions);
    await act(tester, 'Mon garba', 'Ajouter à ma semaine');
    expect(find.text('3 × Garba royal'), findsOneWidget);
    expect(sent(bench), isEmpty);
  });

  testWidgets('supprimer une adresse prévient des repas prévus', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, AppRoutes.addresses);
    for (final (meals, text) in [
      (0, null),
      (1, '1 repas prévu'),
      (2, '2 repas prévus'),
    ]) {
      bench.session
        ..addresses = [benchAddress(plannedMeals: meals)]
        ..selectAddress(benchAddress(plannedMeals: meals));
      await tester.pumpAndSettle();
      await tapOn(tester, find.byIcon(Icons.more_vert));
      await tester.tap(find.text('Supprimer').last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('repas prévu'),
        text == null ? findsNothing : findsOneWidget,
      );
      if (text != null) expect(find.textContaining(text), findsOneWidget);
      await tapOn(tester, 'Annuler');
    }
  });

  testWidgets('le rappel du planning se coupe dans les préférences', (
    tester,
  ) async {
    final bench = GroupBench();
    await bench.open(tester, AppRoutes.notifications);
    expect(find.text('Planning de repas'), findsOneWidget);
    bench.meals.week = weekJson(enabled: false);
    await bench.open(tester, AppRoutes.notifications);
    expect(find.text('Planning de repas'), findsNothing);
  });
}

/// Une commande livrée : un plat reconnu, un autre d'une réponse trop ancienne.
class _PastOrders extends MockOrderRepository {
  @override
  Future<CustomerOrder?> fetchOrder(String orderId) async => CustomerOrder(
    id: orderId,
    userId: 'u1',
    items: [
      OrderItem(
        id: 'l1',
        productName: 'Garba royal',
        imageAsset: '',
        details: '',
        unitPrice: 3500,
        quantity: 2,
        dish: cartLine(dish('meal'), quantity: 2),
      ),
      const OrderItem(
        id: 'l2',
        productName: 'Attiéké',
        imageAsset: '',
        details: '',
        unitPrice: 2000,
        quantity: 1,
      ),
    ],
    address: benchAddress(),
    subtotal: 9000,
    deliveryFee: 1000,
    serviceFee: 0,
    paymentMethodLabel: 'Wave',
    orderStatus: OrderStatus.completed,
    paymentStatus: PaymentStatus.paid,
    productionStatus: ProductionStatus.handedOff,
    deliveryStatus: DeliveryStatus.delivered,
    createdAt: DateTime(2027),
    updatedAt: DateTime(2027),
  );
}
