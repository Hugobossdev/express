import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/checkout_server.dart';
import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';
import 'fixtures/meal_server.dart';

final order = AppRoutes.mealOrder('s1', monday),
    automation = AppRoutes.mealAutomation('s1');

Finder total(int amount) => find.descendant(
  of: find.widgetWithText(SummaryRow, 'Total confirmé'),
  matching: find.text(Formatters.price(amount)),
);
final covered = find.widgetWithText(SummaryRow, 'Couvert par l’abonnement');
final less = find.widgetWithIcon(IconButton, Icons.remove_circle_outline),
    more = find.widgetWithIcon(IconButton, Icons.add_circle_outline);

Future<CheckoutRoutes> checkout(
  WidgetTester tester, {
  void Function(CheckoutRoutes)? given,
  Size size = const Size(390, 2400),
  double scale = 1,
}) async {
  final routes = CheckoutRoutes(GroupBench());
  given?.call(routes);
  await routes.bench.open(
    tester,
    AppRoutes.checkout,
    items: [cartLine(dish('meal'), quantity: routes.quantity)],
    size: size,
    scale: scale,
  );
  return routes;
}

Future<CheckoutRoutes> week(
  WidgetTester tester, {
  String at = AppRoutes.mealWeek,
  List<Map<String, dynamic>>? meals,
  bool automatic = true,
  Map<String, dynamic>? agreement,
  void Function(CheckoutRoutes)? given,
  List<CartItem> cart = const [],
  Size size = const Size(390, 2400),
  double scale = 1,
}) async {
  final routes = CheckoutRoutes(GroupBench());
  routes.bench.meals
    ..week = weekJson(
      automation: automatic,
      meals: meals ?? [mealJson('s1', orderable: true, covered: 3500)],
    )
    ..automation = agreement ?? automationJson();
  given?.call(routes);
  await routes.bench.open(tester, at, items: cart, size: size, scale: scale);
  return routes;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('repas inclus au paiement', () {
    testWidgets('le plus possible d’abord, puis le nombre choisi et le total', (
      tester,
    ) async {
      final routes = await checkout(tester);
      expect(routes.quotes.last['includedMeals'], 'auto');
      expect(find.text('2 utilisés sur 3 disponibles'), findsOneWidget);
      expect(covered, findsOneWidget);
      expect(total(0), findsOneWidget);
      expect(tester.widget<IconButton>(more).onPressed, isNull);
      await tapOn(tester, less);
      expect(routes.quotes.last['includedMeals'], 1);
      expect(find.text('1 utilisé sur 3 disponibles'), findsOneWidget);
      expect(total(3500), findsOneWidget);
      await tapOn(tester, less);
      expect(routes.quotes.last['includedMeals'], 0);
      expect(covered, findsNothing);
      expect(total(8000), findsOneWidget);
      expect(tester.widget<IconButton>(less).onPressed, isNull);
      await tapOn(tester, more);
      expect(total(3500), findsOneWidget);
    });

    testWidgets('aucune ligne sans abonnement', (tester) async {
      await checkout(tester, given: (r) => r.available = null);
      expect(find.text('Repas inclus'), findsNothing);
      expect(covered, findsNothing);
      expect(total(8000), findsOneWidget);
    });

    testWidgets('aucun repas ne s’applique : la raison est écrite', (
      tester,
    ) async {
      await checkout(
        tester,
        given: (r) => r.refusal = 'Ta formule ne couvre pas cette adresse.',
      );
      expect(
        find.text('Ta formule ne couvre pas cette adresse.'),
        findsOneWidget,
      );
      expect(less, findsNothing);
      expect(total(8000), findsOneWidget);
    });

    testWidgets('code promo ou repas inclus, au choix', (tester) async {
      final routes = await checkout(tester);
      await routes.bench.cart.applyCoupon('MOINS');
      await tester.pumpAndSettle();
      expect(covered, findsNothing);
      expect(total(7500), findsOneWidget);
      expect(find.textContaining('ne se cumule pas'), findsOneWidget);
      await tapOn(tester, 'Retirer le code et utiliser mes repas');
      expect(routes.quotes.last.containsKey('couponCode'), isFalse);
      expect(total(0), findsOneWidget);
    });

    testWidgets('un code saisi après un choix de repas le remplace', (
      tester,
    ) async {
      final routes = await checkout(tester);
      await tapOn(tester, less);
      await routes.bench.cart.applyCoupon('MOINS');
      await tester.pumpAndSettle();
      expect(routes.bench.cart.coupon?.code, 'MOINS');
      expect(total(7500), findsOneWidget);
    });

    testWidgets(
      'des repas pris entre-temps : le devis se refait avec le reste',
      (tester) async {
        final routes = await checkout(tester, given: (r) => r.quantity = 3);
        await tapOn(tester, less);
        expect(routes.quotes.last['includedMeals'], 2);
        routes.available = 1;
        await routes.bench.cart.refreshQuote();
        await tester.pumpAndSettle();
        expect(find.text('1 utilisé sur 1 disponible'), findsOneWidget);
        expect(routes.bench.cart.readyToPay, isTrue);
        expect(routes.bench.cart.couponError, isNull);
      },
    );

    testWidgets('tout est couvert : une seule confirmation, sans paiement', (
      tester,
    ) async {
      final routes = await checkout(tester);
      await tapOn(tester, 'Continuer');
      expect(
        find.text('Tes repas inclus couvrent toute la commande.'),
        findsOneWidget,
      );
      await tapOn(tester, 'Confirmer ma commande');
      expect(routes.orders.single['paymentMethod'], 'free');
    });

    testWidgets('supplément en ligne trop petit : expliqué, avec les choix', (
      tester,
    ) async {
      await checkout(
        tester,
        given: (r) => r
          ..cap = 3450
          ..cash = false,
      );
      await tapOn(tester, 'Choisir le paiement');
      await tapOn(tester, 'Carte bancaire');
      expect(
        find.textContaining('utilise un repas inclus de moins'),
        findsOneWidget,
      );
    });

    testWidgets('petit écran et grand texte', (tester) async {
      await checkout(tester, size: const Size(320, 2400), scale: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('2 utilisés sur 3 disponibles'), findsOneWidget);
    });

    test('la réponse du serveur est relue au franc près', () {
      Map<String, dynamic> quote({int covered = 3500}) => {
        'id': 'q',
        'expiresAt': '2027-01-04T10:10:00.000Z',
        'subtotal': 4800,
        'deliveryFee': 0,
        'serviceFee': 0,
        'discount': 0,
        'coveredAmount': covered,
        'total': 1300,
      };
      expect(HttpPricingRepository.quoteFromJson(quote()).coveredAmount, 3500);
      expect(
        () => HttpPricingRepository.quoteFromJson(quote(covered: 3000)),
        throwsA(anything),
      );
    });
  });

  group('commander un repas prévu', () {
    testWidgets(
      '« Commander » quand la plage est ouverte, et le reste à payer',
      (tester) async {
        final routes = await week(
          tester,
          meals: [
            mealJson('s1', orderable: true, covered: 3500),
            mealJson('s2', name: 'Dîner'),
          ],
        );
        expect(find.text('1 000 FCFA à payer'), findsOneWidget);
        expect(find.text('Commander'), findsOneWidget);
        await tapOn(tester, 'Commander');
        expect(routes.bench.location, order);
        expect(find.textContaining('mercredi 6 janvier'), findsOneWidget);
        expect(find.textContaining('12:00 – 12:30'), findsOneWidget);
        expect(find.textContaining('Bureau'), findsOneWidget);
        expect(find.textContaining('2× Garba royal'), findsOneWidget);
        expect(routes.quotes.single, {'includedMeals': 'auto'});
      },
    );

    testWidgets(
      'le panier personnel ne change pas, même après une réponse perdue',
      (tester) async {
        final routes = await week(
          tester,
          at: order,
          cart: [cartLine(dish('meal'), quantity: 4)],
        );
        final bench = routes.bench, saves = bench.personal.saves;
        await tapOn(tester, 'Continuer');
        var lost = true;
        final answer = bench.server.answer;
        bench.server.answer = (r) {
          if (lost && r.method == 'POST' && r.url.path.endsWith('/orders')) {
            lost = false;
            return http.Response('{}', 503);
          }
          return answer(r);
        };
        await tapOn(tester, 'Confirmer ma commande');
        expect(routes.orders, hasLength(1));
        await tapOn(tester, 'Vérifier la création');
        expect(routes.orders, hasLength(2));
        expect(routes.orders.last, routes.orders.first);
        expect(bench.location, '${AppRoutes.tracking}/order-1');
        expect(bench.cart.items.single.quantity, 4);
        expect(bench.personal.saves, saves);
      },
    );

    testWidgets(
      'repas modifié ailleurs : rien n’est commandé sur l’ancien écran',
      (tester) async {
        await week(tester, at: order, given: (r) => r.weekVersion = 1);
        expect(find.textContaining('Ce repas a changé'), findsOneWidget);
        expect(find.text('Continuer'), findsNothing);
      },
    );

    testWidgets('refus du serveur : la raison, et un nouvel essai', (
      tester,
    ) async {
      final routes = await week(tester);
      routes.bench.server.next.add(
        (_) =>
            reply('La cuisine est complète pour ce créneau.', 409, 'SLOT_FULL'),
      );
      await tapOn(tester, 'Commander');
      expect(find.textContaining('vient d’être pris'), findsOneWidget);
      await tapOn(tester, 'Recalculer le devis');
      expect(total(0), findsOneWidget);
    });

    testWidgets('repas déjà commandé ou trop loin : aucun paiement', (
      tester,
    ) async {
      final routes = await week(tester, at: order, meals: [mealJson('s1')]);
      expect(find.text('Ce repas ne se commande pas'), findsOneWidget);
      expect(routes.quotes, isEmpty);
    });

    testWidgets('petit écran et grand texte', (tester) async {
      await week(tester, at: order, size: const Size(320, 2400), scale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('commandes automatiques', () {
    testWidgets('l’accord montre tout avant d’être donné', (tester) async {
      final routes = await week(tester);
      await tapOn(tester, find.byTooltip('Actions pour Déjeuner au bureau'));
      await tapOn(tester, 'Commande automatique');
      expect(routes.bench.location, automation);
      for (final text in [
        'Chaque mercredi à 12:00',
        'mercredi 6 janvier',
        '24 heures avant',
        '2 × Garba royal',
        'Arachide',
        'Bureau',
        'Semaine active',
        '0 FCFA en plus de ton abonnement',
      ]) {
        expect(find.textContaining(text), findsWidgets, reason: text);
      }
      routes.bench.meals.automation = automationJson(state: 'ON');
      await tapOn(tester, 'Autoriser ces commandes');
      final sent = routes.bench.server.writes.single;
      expect(sent.method, 'POST');
      expect(jsonDecode(sent.body), {'version': 3, 'accept': true});
      expect(find.text('Commande automatique activée.'), findsOneWidget);
      expect(find.text('Retirer mon accord'), findsOneWidget);
    });

    testWidgets('le retrait est immédiat', (tester) async {
      final routes = await week(
        tester,
        at: automation,
        agreement: automationJson(state: 'ON'),
      );
      expect(find.text('Autoriser ces commandes'), findsNothing);
      routes.bench.meals.automation = automationJson();
      await tapOn(tester, 'Retirer mon accord');
      expect(routes.bench.server.writes.single.method, 'DELETE');
      expect(find.text('Autoriser ces commandes'), findsOneWidget);
    });

    testWidgets('impossible : la raison est écrite, sans bouton', (
      tester,
    ) async {
      await week(
        tester,
        at: automation,
        agreement: automationJson(
          reason: 'Ta formule ne couvre pas tout : il resterait 500 F à payer à chaque fois.',
        ),
      );
      expect(find.textContaining('il resterait 500 F'), findsOneWidget);
      expect(find.text('Autoriser ces commandes'), findsNothing);
    });

    testWidgets('série modifiée depuis : rien n’est accepté sans relecture', (
      tester,
    ) async {
      final routes = await week(tester, at: automation);
      routes.bench.server.next.add(
        (_) => reply('Ce repas a changé. Relis-le.', 409, 'MEAL_CHANGED'),
      );
      routes.bench.meals.automation = automationJson(version: 4);
      await tapOn(tester, 'Autoriser ces commandes');
      expect(find.text('Ce repas a changé. Relis-le.'), findsOneWidget);
      await tapOn(tester, 'Autoriser ces commandes');
      expect(jsonDecode(routes.bench.server.writes.last.body)['version'], 4);
    });

    testWidgets('accord à confirmer ou arrêté : la cause est dite', (
      tester,
    ) async {
      final routes = await week(
        tester,
        at: automation,
        agreement: automationJson(state: 'TO_CONFIRM'),
      );
      expect(find.textContaining('a changé depuis ton accord'), findsOneWidget);
      expect(find.text('Retirer mon accord'), findsOneWidget);
      routes.bench.meals.automation = automationJson(
        state: 'STOPPED',
        stopped: 'SUBSCRIPTION_ENDED',
      );
      await routes.bench.open(tester, automation);
      expect(find.textContaining('abonnement est terminé'), findsOneWidget);
      expect(find.text('Autoriser ces commandes'), findsOneWidget);
    });

    testWidgets(
      'option fermée : rien n’est proposé, l’accord se retire encore',
      (tester) async {
        final routes = await week(tester, automatic: false);
        await tapOn(tester, find.byTooltip('Actions pour Déjeuner au bureau'));
        expect(find.text('Commande automatique'), findsNothing);
        routes.bench.meals.automation = automationJson(
          state: 'ON',
          enabled: false,
        );
        await routes.bench.open(tester, automation);
        expect(find.textContaining('ne sont pas ouvertes'), findsOneWidget);
        expect(find.text('Retirer mon accord'), findsOneWidget);
      },
    );

    testWidgets('sans réseau : réessayer', (tester) async {
      final routes = await week(tester);
      routes.bench.server.next.add((_) => http.Response('{}', 503));
      routes.bench.router.push(automation);
      await tester.pumpAndSettle();
      await tapOn(tester, 'Réessayer');
      expect(find.text('Autoriser ces commandes'), findsOneWidget);
    });

    testWidgets('la semaine dit ce qui partira seul', (tester) async {
      await week(
        tester,
        meals: [
          mealJson('s1', automation: 'ON', automatic: true),
          mealJson('s2', automation: 'ON', state: 'TO_CONFIRM'),
          mealJson('s3', automation: 'TO_CONFIRM'),
          mealJson('s4', automation: 'STOPPED'),
        ],
      );
      for (final text in [
        'Commande automatique la veille',
        'À commander toi-même cette semaine',
        'Commande automatique à confirmer',
        'Commande automatique arrêtée',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('petit écran et grand texte', (tester) async {
      await week(tester, at: automation, size: const Size(320, 2400), scale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('commande', () {
    Map<String, dynamic> row({int covered = 3500, int total = 0}) => {
      'id': 'order-1',
      'status': 'CONFIRMED',
      'paymentStatus': 'SUCCEEDED',
      'paymentMethod': 'free',
      'subtotal': 3500,
      'coveredAmount': covered,
      'total': total,
      'automatic': true,
      'includedMeals': {'quantity': 1, 'returned': 1},
    };

    test(
      'le montant couvert compte dans le total et survit au cache',
      () async {
        Map<String, dynamic> data = row();
        final bench = GroupBench();
        bench.server.answer = (_) => http.Response(
          encodeApiFixture({'data': data}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
        final orders = HttpOrderRepository(bench.server.api);
        final read = (await orders.fetchOrder('order-1'))!;
        final cached = CustomerOrder.fromJson(
          jsonDecode(jsonEncode(read.toJson())) as Map<String, dynamic>,
        );
        for (final order in [read, cached]) {
          expect(
            [order.coveredAmount, order.total, order.automatic],
            [3500, 0, true],
          );
          expect(order.paymentLabel, 'Compris dans ton abonnement');
        }
        data = row(covered: 3000);
        await expectLater(orders.fetchOrder('order-1'), throwsA(anything));
      },
    );

    testWidgets('le reçu montre la part couverte et l’origine', (tester) async {
      final routes = CheckoutRoutes(GroupBench())..order = row();
      await routes.bench.open(tester, '${AppRoutes.orderDetail}/order-1');
      expect(covered, findsOneWidget);
      expect(find.text('Commande automatique'), findsOneWidget);
      expect(find.text('1 repas rendu'), findsOneWidget);
      expect(find.text('Compris dans ton abonnement'), findsOneWidget);
    });
  });
}
