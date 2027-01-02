import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_router.dart';
import 'package:miadounou/features/checkout/server_payment_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';
import 'fixtures/meal_server.dart';
import 'fixtures/subscription_server.dart';

const page = AppRoutes.subscription, payment = AppRoutes.subscriptionPayment;
final plan = AppRoutes.plan('plan-1');

GroupBench bench({
  bool enabled = true,
  List<Map<String, dynamic>>? plans,
  Map<String, dynamic>? subscription,
}) => GroupBench()
  ..orders = PayingOrders()
  ..subscriptions.enabled = enabled
  ..subscriptions.plans = plans ?? [planJson('plan-1')]
  ..subscriptions.subscription = subscription;

Future<void> confirm(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

/// Un sablier tourne pendant l'attente : rien ne se stabilise.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> payWith(
  WidgetTester tester,
  String channel, {
  String? code,
}) async {
  await tester.tap(find.byKey(ValueKey('pay-$channel')));
  await settle(tester);
  await tester.enterText(find.byKey(const ValueKey('pay-phone')), '0777568646');
  if (code != null) {
    await tester.enterText(find.byKey(const ValueKey('pay-otp')), code);
  }
  await settle(tester);
  await tester.tap(find.byKey(const ValueKey('pay-submit')));
  await settle(tester);
}

Finder text(String part) => find.textContaining(part);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  List<http.Request> sent(GroupBench b) => b.server.writes;
  List<http.Request> pays(GroupBench b) => [
    for (final r in sent(b))
      if (r.url.path.endsWith('/pay')) r,
  ];

  group('choisir', () {
    testWidgets('sans formule publiée : un message, aucune offre inventée', (
      tester,
    ) async {
      await bench(plans: []).open(tester, page);
      expect(find.text('Aucune formule pour le moment'), findsOneWidget);
      expect(text('FCFA'), findsNothing);
      expect(text('Payer'), findsNothing);
    });

    testWidgets('option fermée : rien à souscrire, aucune entrée au compte', (
      tester,
    ) async {
      final b = bench(enabled: false);
      await b.open(tester, page);
      expect(find.text('Abonnements fermés'), findsOneWidget);
      expect(text('Semaine active'), findsNothing);
      b.router.go(AppRoutes.account);
      await tester.pumpAndSettle();
      expect(find.text('Mon abonnement'), findsNothing);
    });

    testWidgets(
      'première lecture en échec : on le dit, puis on peut réessayer',
      (tester) async {
        final b = bench();
        final usual = b.server.answer;
        b.server.answer = (r) => r.url.path.contains('/subscriptions')
            ? reply('panne', 503)
            : usual(r);
        await b.open(tester, page);
        expect(find.text('Abonnement indisponible'), findsOneWidget);
        b.server.answer = usual;
        await tapOn(tester, 'Réessayer');
        expect(find.text('Semaine active'), findsOneWidget);
      },
    );

    testWidgets(
      'avant l’accord : toutes les conditions et un exemple chiffré',
      (tester) async {
        final b = bench();
        await b.open(tester, AppRoutes.account);
        await tapOn(tester, 'Mon abonnement');
        expect(b.location, page);
        await tapOn(tester, 'Semaine active');
        expect(b.location, plan);
        for (final part in [
          '15 000 FCFA',
          '7 jours',
          '5 repas',
          'Plats du jour, Grillades',
          'lundi au vendredi',
          'Cocody, Plateau',
          'Livraison comprise',
          'Un plat à 4 500 FCFA avec 300 FCFA d’options : tu paies 800 FCFA',
          'Boissons, gâteaux sur commande, options payantes et commandes de groupe',
          'reportés une seule fois',
          '14 jours',
          'pas de remboursement automatique',
        ]) {
          expect(text(part), findsWidgets, reason: part);
        }
        expect(sent(b), isEmpty);
      },
    );

    testWidgets('sans limite de zone ni livraison comprise : c’est écrit', (
      tester,
    ) async {
      await bench(
        plans: [
          planJson(
            'plan-1',
            terms: termsJson(
              zones: [],
              deliveryIncluded: false,
              deliveryDays: [1, 3, 6],
            ),
          ),
        ],
      ).open(tester, plan);
      expect(text('Toutes les zones desservies'), findsOneWidget);
      expect(text('lundi, mercredi, samedi'), findsOneWidget);
      expect(text('Livraison à payer à chaque commande'), findsOneWidget);
    });

    testWidgets(
      'accepter envoie la formule et sa version lues, puis le paiement s’ouvre',
      (tester) async {
        final b = bench();
        await b.open(tester, plan);
        await tapOn(tester, 'Accepter et payer 15 000 FCFA');
        expect(sent(b).first.url.path, endsWith('/subscriptions'));
        expect(b.body(0), {'planId': 'plan-1', 'version': 2});
        expect(b.location, payment);
        expect(text('15 000 FCFA'), findsWidgets);
      },
    );

    testWidgets(
      'réponse perdue : la même demande est vérifiée, jamais doublée',
      (tester) async {
        final b = bench();
        await b.open(tester, plan);
        b.server.next.add((_) => reply('coupure', 503));
        await tapOn(tester, 'Accepter et payer 15 000 FCFA');
        expect(b.location, plan);
        await tapOn(tester, 'Vérifier la demande');
        final keys = [for (final r in sent(b)) r.headers['Idempotency-Key']];
        expect(keys.take(2).toSet(), hasLength(1));
        expect(b.location, payment);
      },
    );

    testWidgets('formule modifiée entre-temps : relue avant tout accord', (
      tester,
    ) async {
      final b = bench();
      await b.open(tester, plan);
      b.subscriptions.plans = [
        planJson('plan-1', version: 3, terms: termsJson(price: 18000)),
      ];
      b.server.next.add(
        (_) => reply('Cette formule vient de changer.', 409, 'PLAN_CHANGED'),
      );
      await tapOn(tester, 'Accepter et payer 15 000 FCFA');
      expect(text('Cette formule vient de changer.'), findsOneWidget);
      await tapOn(tester, 'Accepter et payer 18 000 FCFA');
      expect(b.body(1)['version'], 3);
    });

    testWidgets('une formule retirée ne se choisit plus', (tester) async {
      await bench(plans: []).open(tester, plan);
      expect(find.text('Formule retirée'), findsOneWidget);
      expect(text('Accepter'), findsNothing);
    });
  });

  group('payer', () {
    testWidgets('demande ouverte : aucun droit, à payer ou à annuler', (
      tester,
    ) async {
      final b = bench(subscription: pendingJson());
      await b.open(tester, page);
      expect(find.text('Paiement à terminer'), findsOneWidget);
      expect(text('Aucun repas n’est crédité avant'), findsOneWidget);
      expect(text('disponible'), findsNothing);
      await tapOn(tester, 'Annuler la demande');
      b.subscriptions.subscription = null;
      await confirm(tester, 'Annuler la demande');
      expect(sent(b).single.url.path, endsWith('/sub-1/cancel'));
      expect(b.body(0), {'periodId': 'p1'});
    });

    testWidgets(
      'Orange refusé : le motif s’affiche, le code s’efface, un nouvel essai part',
      (tester) async {
        final b = bench(subscription: pendingJson());
        await b.open(tester, payment);
        expect(find.byKey(const ValueKey('pay-cash')), findsNothing);
        b.subscriptions.attempt = attemptJson(
          'i1',
          status: 'FAILED',
          failure: 'Code de paiement invalide.',
        );
        await payWith(tester, 'orange-money-ci', code: '1234');
        expect(jsonDecode(pays(b).single.body), {
          'channel': 'orange-money-ci',
          'payer': {'phone': '0777568646', 'otp': '1234'},
        });
        expect(text('Code de paiement invalide.'), findsOneWidget);
        expect(text('1234'), findsNothing);
        final prefs = await SharedPreferences.getInstance();
        for (final key in prefs.getKeys()) {
          expect('${prefs.get(key)}', isNot(contains('1234')));
        }
        await payWith(tester, 'orange-money-ci', code: '5678');
        expect({
          for (final r in pays(b)) r.headers['Idempotency-Key'],
        }, hasLength(2));
      },
    );

    testWidgets(
      'réponse de paiement perdue : la même tentative est rejouée, sans garder le code',
      (tester) async {
        final b = bench(subscription: pendingJson());
        await b.open(tester, payment);
        await tester.tap(find.byKey(const ValueKey('pay-orange-money-ci')));
        await settle(tester);
        b.server.next.add((_) => reply('coupure', 503));
        await payWith(tester, 'orange-money-ci', code: '1234');
        expect(text('1234'), findsNothing);
        expect(text('Vérifie le paiement avant de réessayer'), findsOneWidget);
        b.subscriptions.attempt = attemptJson('i1', status: 'FAILED');
        await payWith(tester, 'orange-money-ci', code: '5678');
        expect({
          for (final r in pays(b)) r.headers['Idempotency-Key'],
        }, hasLength(1));
      },
    );

    testWidgets(
      'MTN : on attend le téléphone, puis l’abonnement est actif une seule fois',
      (tester) async {
        final b = bench(subscription: pendingJson());
        await b.open(tester, payment);
        b.subscriptions.attempt = attemptJson(
          'i1',
          channel: 'mtn-ci',
          nextAction: {'type': 'await_confirmation'},
        );
        await payWith(tester, 'mtn-ci');
        expect(
          find.text('Valide le paiement sur ton téléphone'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('pay-submit')), findsNothing);
        b.subscriptions.subscription = subscriptionJson(available: 5);
        await tester.pump(ServerPaymentPage.pollInterval);
        await tester.pumpAndSettle();
        expect(find.text('Abonnement actif'), findsOneWidget);
        expect(text('5 repas'), findsWidgets);
        expect(pays(b), hasLength(1));
        await tapOn(tester, 'Voir mon abonnement');
        expect(b.location, page);
      },
    );

    testWidgets('écran rouvert : l’attente du téléphone est retrouvée', (
      tester,
    ) async {
      final b = bench(subscription: pendingJson())
        ..subscriptions.attempt = attemptJson(
          'i1',
          channel: 'mtn-ci',
          nextAction: {'type': 'await_confirmation'},
        );
      await b.open(tester, page);
      await tester.tap(find.text('Continuer le paiement'));
      await settle(tester);
      expect(find.text('Valide le paiement sur ton téléphone'), findsOneWidget);
      await tester.tap(find.text('Changer de moyen de paiement'));
      await settle(tester);
      expect(find.byKey(const ValueKey('pay-submit')), findsOneWidget);
    });

    testWidgets(
      'délai passé : aucun repas, et ce que devient un paiement tardif',
      (tester) async {
        final b = bench(subscription: pendingJson());
        await b.open(tester, payment);
        b.subscriptions.subscription = null;
        b.server.answer = (r) => r.url.path.endsWith('/payment/refresh')
            ? reply({
                'periodId': 'p1',
                'periodStatus': 'EXPIRED',
                'subscription': subscriptionJson(
                  status: 'EXPIRED',
                  current: false,
                  available: 0,
                ),
              })
            : b.subscriptions(r);
        await tapOn(tester, 'Vérifier le paiement');
        expect(find.text('Demande expirée'), findsOneWidget);
        expect(text('24 heures'), findsOneWidget);
        expect(find.byKey(const ValueKey('pay-submit')), findsNothing);
      },
    );

    testWidgets(
      'opérateur muet : pas de second débit, et le texte parle d’abonnement',
      (tester) async {
        final b = bench(subscription: pendingJson());
        await b.open(tester, payment);
        b.server.next.add((_) => reply('incertain', 503, 'PAYMENT_UNCERTAIN'));
        await payWith(tester, 'mtn-ci');
        expect(text('Pour éviter un double débit'), findsOneWidget);
        expect(text('commande'), findsNothing);
        expect(find.byKey(const ValueKey('pay-submit')), findsNothing);
      },
    );

    testWidgets('sans demande ouverte : rien à payer', (tester) async {
      final b = bench();
      await b.open(tester, payment);
      expect(find.text('Rien à payer'), findsOneWidget);
      await tapOn(tester, 'Voir mon abonnement');
      expect(b.location, page);
    });
  });

  group('suivre', () {
    testWidgets(
      'compteurs, échéance, repas rendus et historique mènent aux commandes',
      (tester) async {
        final b = bench(
          subscription: subscriptionJson(
            carried: 1,
            returned: 2,
            grace: [
              {'meals': 2, 'until': '2027-01-20T10:00:00.000Z'},
            ],
            uses: [
              {
                'orderId': 'o1',
                'quantity': 1,
                'amount': 3500,
                'returnedAt': null,
                'createdAt': '2027-01-05T11:00:00.000Z',
                'deliveryAt': '2027-01-06T12:00:00.000Z',
              },
              {
                'orderId': 'o2',
                'quantity': 2,
                'amount': 7000,
                'returnedAt': '2027-01-06T11:00:00.000Z',
                'createdAt': '2027-01-05T11:00:00.000Z',
                'deliveryAt': null,
              },
            ],
          ),
        );
        await b.open(tester, page);
        for (final (label, value) in [
          ('Disponibles', '3'),
          ('dont reportés', '1'),
          ('Réservés', '1'),
          ('Consommés', '1'),
          ('Restitués', '2'),
        ]) {
          final row = find.ancestor(
            of: find.text(label),
            matching: find.byType(SummaryRow),
          );
          expect(
            find.descendant(of: row.first, matching: find.text(value)),
            findsOneWidget,
            reason: label,
          );
        }
        // La fin est à minuit : le dernier jour utile est le 12.
        expect(text('mardi 12 janvier'), findsWidgets);
        expect(
          text('2 repas rendus, utilisables jusqu’au mercredi 20 janvier'),
          findsOneWidget,
        );
        expect(text('Restitué'), findsWidgets);
        expect(text('3 500 FCFA'), findsOneWidget);
        expect(text('ouvre 3 jours avant la fin'), findsOneWidget);
        await tapOn(tester, text('mercredi 6 janvier'));
        expect(b.location, '${AppRoutes.orderDetail}/o1');
      },
    );

    testWidgets('renouveler : le report est montré avant l’accord', (
      tester,
    ) async {
      final b = bench(
        plans: [
          planJson('plan-1'),
          planJson('plan-2', terms: termsJson(name: 'Mois complet', days: 30)),
        ],
        subscription: subscriptionJson(
          renewal: (allowed: true, reason: null, carried: 3),
        ),
      );
      await b.open(tester, page);
      expect(text('Ta formule actuelle'), findsOneWidget);
      await tapOn(tester, 'Mois complet');
      expect(text('3 repas reportés dans la nouvelle période'), findsOneWidget);
      await tapOn(tester, 'Accepter et payer 15 000 FCFA');
      expect(sent(b).first.url.path, endsWith('/subscriptions/sub-1/renew'));
      expect(b.body(0), {'planId': 'plan-2', 'version': 2});
    });

    testWidgets(
      'formules fermées : les repas payés restent visibles, rien à renouveler',
      (tester) async {
        final b = bench(
          enabled: false,
          subscription: subscriptionJson(
            renewal: (allowed: true, reason: null, carried: 3),
          ),
        );
        await b.open(tester, page);
        expect(find.text('Disponibles'), findsOneWidget);
        expect(text('Ta formule actuelle'), findsNothing);
        b.router.go(AppRoutes.account);
        await tester.pumpAndSettle();
        expect(find.text('Mon abonnement'), findsOneWidget);
      },
    );

    testWidgets('pause confirmée, puis reprise', (tester) async {
      final b = bench(subscription: subscriptionJson());
      await b.open(tester, page);
      await tapOn(tester, 'Mettre en pause');
      expect(text('14 jours'), findsWidgets);
      expect(text('déjà confirmées seront livrées'), findsOneWidget);
      await confirm(tester, 'Annuler');
      expect(sent(b), isEmpty);
      await tapOn(tester, 'Mettre en pause');
      b.subscriptions.subscription = subscriptionJson(
        status: 'PAUSED',
        pauseDates: {
          'pausedAt': '2027-01-06T10:00:00.000Z',
          'resumedAt': null,
          'pauseEndsAt': '2027-01-20T10:00:00.000Z',
        },
        pause: (allowed: false, reason: 'Déjà utilisée.'),
      );
      await confirm(tester, 'Mettre en pause');
      expect(sent(b).single.url.path, endsWith('/sub-1/pause'));
      expect(text('En pause jusqu’au mercredi 20 janvier'), findsOneWidget);
      await tapOn(tester, 'Reprendre');
      await confirm(tester, 'Reprendre');
      expect(sent(b).last.url.path, endsWith('/sub-1/resume'));
    });

    testWidgets('résilier vise la dernière période payée et dit la suite', (
      tester,
    ) async {
      final b = bench(
        subscription: subscriptionJson(
          next: periodJson('p2'),
          last: periodJson('p2', endsAt: '2027-01-20T00:00:00.000Z'),
        ),
      );
      await b.open(tester, page);
      expect(text('Période suivante déjà payée'), findsOneWidget);
      await tapOn(tester, 'Résilier');
      expect(text('jusqu’au mardi 19 janvier'), findsOneWidget);
      expect(text('Il n’y a pas de remboursement automatique'), findsWidgets);
      b.subscriptions.subscription = subscriptionJson(cancelAtEnd: true);
      await confirm(tester, 'Résilier');
      expect(b.body(0), {'periodId': 'p2'});
      expect(find.text('Abonnement résilié'), findsOneWidget);
      expect(find.text('Résilier'), findsNothing);
    });

    testWidgets('fin passée : les repas attendent le renouvellement', (
      tester,
    ) async {
      await bench(
        subscription: subscriptionJson(
          status: 'ENDED',
          current: false,
          last: periodJson('p1'),
          renewal: (allowed: true, reason: null, carried: 3),
          pause: (allowed: false, reason: null),
        ),
      ).open(tester, page);
      expect(text('inutilisables'), findsOneWidget);
      expect(text('Ta formule actuelle'), findsOneWidget);
      expect(find.text('Résilier'), findsNothing);
      expect(find.text('Mettre en pause'), findsNothing);
    });

    testWidgets('action sans réponse : on demande de vérifier', (tester) async {
      final b = bench(subscription: subscriptionJson());
      await b.open(tester, page);
      await tapOn(tester, 'Mettre en pause');
      b.server.next.add((_) => reply('coupure', 503));
      await confirm(tester, 'Mettre en pause');
      expect(text('pas confirmée'), findsOneWidget);
    });
  });

  testWidgets('la semaine rappelle les repas restants et la fin', (
    tester,
  ) async {
    final b = bench(subscription: subscriptionJson())
      ..meals.week = weekJson(meals: [mealJson('s1')]);
    await b.open(tester, AppRoutes.mealWeek);
    await tapOn(
      tester,
      'Abonnement : 3 repas disponibles · fin le mardi 12 janvier',
    );
    expect(b.location, page);
  });

  testWidgets('supprimer son compte signale les repas payés restants', (
    tester,
  ) async {
    final b = bench(subscription: subscriptionJson());
    await b.open(tester, AppRoutes.privacy);
    await tapOn(tester, 'Demander la suppression de mon compte');
    expect(
      text('Il te reste 3 repas payés dans ton abonnement'),
      findsOneWidget,
    );
  });

  testWidgets('une notification d’abonnement ouvre Mon abonnement', (
    tester,
  ) async {
    final b = bench(subscription: subscriptionJson());
    await b.open(tester, AppRoutes.account);
    NotificationRouter(b.router).open(
      const ParsedNotification(
        title: '',
        body: '',
        event: 'SUBSCRIPTION_ENDING',
        action: 'OPEN_SUBSCRIPTION',
        data: {},
      ),
    );
    await tester.pumpAndSettle();
    expect(b.location, page);
  });

  testWidgets('petit écran et grand texte : rien ne déborde', (tester) async {
    for (final (location, subscription) in [
      (page, null),
      (plan, null),
      (payment, pendingJson()),
      (page, pendingJson()),
      (
        page,
        subscriptionJson(
          renewal: (allowed: true, reason: null, carried: 3),
          next: periodJson('p2'),
          uses: [
            {
              'orderId': 'o1',
              'quantity': 1,
              'amount': 3500,
              'returnedAt': null,
              'createdAt': '2027-01-05T11:00:00.000Z',
              'deliveryAt': '2027-01-06T12:00:00.000Z',
            },
          ],
        ),
      ),
    ]) {
      final b = bench(subscription: subscription);
      await b.open(tester, location, size: const Size(320, 3600), scale: 2);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
