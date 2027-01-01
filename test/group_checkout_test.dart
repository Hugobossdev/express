import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/group_bench.dart';
import 'fixtures/group_server.dart';

/// Koffi organise ; Awa n'a pas terminé ; Yao n'a rien choisi.
Map<String, dynamic> lunch({
  String status = 'OPEN',
  int version = 1,
  bool owner = true,
  bool done = false,
  bool withYao = true,
  Map<String, dynamic>? awaLine,
  String? requestedTime,
  String? slotLabel,
  String? orderId,
  String? orderStep,
  bool canResume = false,
  DateTime? expiresAt,
}) => groupJson(
  status: status,
  version: version,
  owner: owner,
  requestedTime: requestedTime,
  slotLabel: slotLabel,
  orderId: orderId,
  orderStep: orderStep,
  canResume: canResume,
  expiresAt: expiresAt,
  members: [
    groupMember(
      'm1',
      'Koffi',
      owner: true,
      me: owner,
      lines: [groupLine('l1')],
    ),
    groupMember(
      'm2',
      'Awa',
      me: !owner,
      done: done,
      lines: [awaLine ?? groupLine('l2', product: 'Alloco poisson')],
    ),
    if (withYao) groupMember('m3', 'Yao'),
  ],
);

/// Le serveur d'un groupe qu'on verrouille et qu'on paie.
class Till {
  Till(Map<String, dynamic> view) : bench = GroupBench(view: view) {
    bench.orders = HttpOrderRepository(bench.server.api);
    final ordinary = bench.server.answer;
    bench.server.answer = (r) {
      final path = r.url.path;
      if (path.endsWith('/payment-options')) {
        return reply({
          'provider': 'saspay',
          'mode': 'redirect',
          'environment': 'live',
          'minimumAmount': 200,
          'cashOnDelivery': true,
          'channels': <Object>[],
        });
      }
      if (path.endsWith('/lock')) return _lock(r);
      if (path.endsWith('/orders') && r.method == 'POST') {
        created.add(r);
        return createRefusals.isEmpty ? order() : createRefusals.removeAt(0);
      }
      if (path.endsWith('/orders')) {
        return reply({'items': <Object>[], 'nextCursor': null});
      }
      if (path.contains('/orders/')) return order();
      return ordinary(r);
    };
  }
  final GroupBench bench;
  final lockRefusals = <http.Response>[], createRefusals = <http.Response>[];
  final created = <http.Request>[];
  int locks = 0, delivery = 1000;
  List<Object> items = [];

  http.Response order() => http.Response(
    encodeApiFixture({
      'data': {
        'id': 'order-1',
        'status': 'CONFIRMED',
        'paymentMethod': 'cash',
        'paymentStatus': 'PENDING',
        'productionStatus': 'QUEUED',
        'deliveryStatus': 'UNASSIGNED',
        'customerStatus': 'confirmed',
        'subtotal': 7000,
        'deliveryFee': 1000,
        'serviceFee': 0,
        'discount': 0,
        'total': 8000,
        if (items.isNotEmpty) 'items': items,
      },
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  http.Response _lock(http.Request r) {
    if (lockRefusals.isNotEmpty) return lockRefusals.removeAt(0);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final coupon = body['couponCode'] as String?;
    final discount = coupon == null ? 0 : 500;
    final subtotal = (bench.server.view['members'] as List).fold<int>(
      0,
      (sum, m) => sum + (m['subtotal'] as int),
    );
    bench.server.view = {
      ...bench.server.view,
      'version': (bench.server.view['version'] as int) + 1,
      'status': 'LOCKED',
      'requestedTime': body['requestedTime'],
      'slotLabel': body['requestedTime'] == null
          ? null
          : 'Demain 13:00 – 13:30',
      'totals': {
        'subtotal': subtotal,
        'deliveryFee': delivery,
        'discount': discount,
        'serviceFee': 0,
        'total': subtotal + delivery - discount,
      },
      'quote': {
        'id': 'q${++locks}',
        'expiresAt': '2030-01-01T00:00:00.000Z',
        'validForSeconds': 600,
        'couponCode': coupon,
      },
    };
    return reply(bench.server.view);
  }

  List<Map<String, dynamic>> get lockBodies => [
    for (final r in bench.server.writes)
      if (r.url.path.endsWith('/lock'))
        jsonDecode(r.body) as Map<String, dynamic>,
  ];
}

const checkout = '/groupe/g1/commander';
const cashButton = 'Commander · paiement à la livraison';

Future<void> payCash(WidgetTester tester) async {
  await tapOn(tester, 'Choisir le paiement');
  await tapOn(tester, find.textContaining('Espèces'));
  await tapOn(tester, cashButton);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'verrouiller : ceux qui n’ont pas terminé et ceux sans plat sont nommés ; on peut attendre',
    (tester) async {
      final till = Till(lunch());
      await till.bench.open(tester, '/groupe/g1');
      await tapOn(tester, 'Verrouiller et commander');
      expect(find.textContaining('Awa n’a pas terminé'), findsOneWidget);
      expect(find.textContaining('Yao n’a aucun plat'), findsOneWidget);
      await tapOn(tester, 'Attendre');
      expect(till.locks, 0);
      await tapOn(tester, 'Verrouiller et commander');
      await tapOn(tester, 'Verrouiller');
      expect(till.bench.location, checkout);
      expect(till.locks, 1);
      expect(find.text('Alloco poisson', findRichText: true), findsNothing);
      expect(find.textContaining('Alloco poisson'), findsOneWidget);
      expect(find.text('Total confirmé'), findsWidgets);
    },
  );

  testWidgets('tout le monde a terminé : pas de question', (tester) async {
    final till = Till(lunch(done: true, withYao: false));
    await till.bench.open(tester, '/groupe/g1');
    await tapOn(tester, 'Verrouiller et commander');
    expect(till.bench.location, checkout);
  });

  testWidgets(
    'plat devenu impossible : nommé avec la personne, puis retour au groupe pour le supprimer',
    (tester) async {
      final till = Till(lunch(done: true, withYao: false));
      await till.bench.open(tester, '/groupe/g1');
      till.lockRefusals.add(
        reply(
          'Un plat ne peut plus être commandé. Il faut le changer ou le supprimer.',
          409,
          'GROUP_LINES_BLOCKED',
        ),
      );
      till.bench.server.view = lunch(
        version: 2,
        done: true,
        withYao: false,
        awaLine: groupLine(
          'l2',
          product: 'Alloco poisson',
          blocked: 'Ce plat est épuisé.',
        ),
      );
      await tapOn(tester, 'Verrouiller et commander');
      expect(
        find.textContaining('Awa, Alloco poisson : Ce plat est épuisé.'),
        findsOneWidget,
      );
      expect(find.text('Choisir le paiement'), findsNothing);
      await tapOn(tester, 'Revoir les plats');
      expect(till.bench.location, '/groupe/g1');
      expect(find.byTooltip('Supprimer Alloco poisson'), findsOneWidget);
    },
  );

  testWidgets('prix changé depuis l’ajout : montré avant de payer', (
    tester,
  ) async {
    final till = Till(lunch(awaLine: groupLine('l2', price: 4200, was: 4000)));
    await till.bench.open(tester, checkout);
    expect(find.textContaining('4 000 FCFA à 4 200 FCFA'), findsOneWidget);
  });

  testWidgets(
    'coupon : renvoyé à chaque devis ; refusé, il est retiré et le reste tient',
    (tester) async {
      final till = Till(lunch());
      await till.bench.open(tester, checkout);
      await tester.enterText(
        find.widgetWithText(TextField, 'Code promo'),
        'MIA10',
      );
      await tapOn(tester, 'Appliquer');
      expect(till.lockBodies.last['couponCode'], 'MIA10');
      expect(find.text('- 500 FCFA'), findsOneWidget);
      // Revenir plus tard renouvelle le devis sans perdre le code.
      await till.bench.open(tester, checkout);
      expect(till.lockBodies.last['couponCode'], 'MIA10');
      till.lockRefusals.add(
        reply('Ce code a déjà été utilisé.', 409, 'COUPON_INVALID'),
      );
      await tapOn(tester, 'Choisir un créneau');
      await tapOn(tester, '13:00 – 13:30');
      expect(find.textContaining('Ce code a déjà été utilisé.'), findsWidgets);
      expect(till.lockBodies.last.containsKey('couponCode'), isFalse);
      expect(till.lockBodies.last['requestedTime'], '2026-12-29T13:00:00.000Z');
      expect(find.text('Choisir le paiement'), findsOneWidget);
    },
  );

  testWidgets(
    'plage proposée complète au verrouillage : message clair, autre plage, groupe gardé',
    (tester) async {
      final till = Till(
        lunch(
          requestedTime: '2026-12-29T13:30:00.000Z',
          slotLabel: 'Mardi 13:30 – 14:00',
        ),
      );
      till.lockRefusals.add(
        reply('Ce créneau vient de se remplir.', 409, 'SLOT_FULL'),
      );
      await till.bench.open(tester, checkout);
      expect(
        till.lockBodies.single['requestedTime'],
        '2026-12-29T13:30:00.000Z',
      );
      expect(find.textContaining('Mardi 13:30 – 14:00'), findsWidgets);
      expect(
        tester
            .widget<ElevatedButton>(
              find.widgetWithText(ElevatedButton, 'Choisir le paiement'),
            )
            .onPressed,
        isNull,
      );
      await tapOn(tester, '13:00 – 13:30');
      expect(till.lockBodies.last['requestedTime'], '2026-12-29T13:00:00.000Z');
      await tapOn(tester, 'Choisir le paiement');
      expect(find.text('Paiement'), findsOneWidget);
    },
  );

  testWidgets(
    'une seule commande malgré deux appuis ; le panier personnel ne bouge pas',
    (tester) async {
      final till = Till(lunch());
      await till.bench.open(
        tester,
        checkout,
        items: [cartLine(dish('meal'), quantity: 2)],
      );
      await tapOn(tester, 'Choisir le paiement');
      await tapOn(tester, find.textContaining('Espèces'));
      await tester.tap(find.text(cashButton));
      await tester.tap(find.text(cashButton));
      await tester.pumpAndSettle();
      expect(till.created, hasLength(1));
      expect(jsonDecode(till.created.single.body)['quoteId'], 'q1');
      expect(till.bench.location, '/suivi/order-1');
      expect(till.bench.cart.items.single.quantity, 2);
      // Une seule écriture : celle qui a préparé ce panier à l'ouverture du test.
      expect(till.bench.personal.saves, 1);
      expect(till.bench.orders.creationAttempt, isNull);
    },
  );

  testWidgets(
    'devis dépassé au paiement : verrouillé de nouveau, total revu, second accord demandé',
    (tester) async {
      final till = Till(lunch());
      await till.bench.open(tester, checkout);
      till.createRefusals.add(
        reply('Le groupe a changé depuis ce devis.', 409, 'GROUP_QUOTE_STALE'),
      );
      till.delivery = 1500;
      await payCash(tester);
      expect(find.textContaining('vérifie le total'), findsOneWidget);
      expect(find.textContaining('8 500 FCFA'), findsWidgets);
      await tapOn(tester, cashButton);
      expect(jsonDecode(till.created.last.body)['quoteId'], 'q2');
    },
  );

  testWidgets(
    'réponse perdue, vérifiée depuis l’écran ordinaire : même demande, panier personnel intact',
    (tester) async {
      final till = Till(lunch());
      await till.bench.open(
        tester,
        checkout,
        items: [cartLine(dish('meal'), quantity: 2)],
      );
      till.createRefusals.add(reply('panne', 503));
      await payCash(tester);
      expect(find.text('Vérifier la création'), findsOneWidget);
      // L'application est relancée : la tentative gardée sur l'appareil revient.
      final again = HttpOrderRepository(till.bench.server.api)
        ..resetLocal(signedIn: true);
      till.bench.orders = again;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await till.bench.open(
        tester,
        '/paiement',
        items: [cartLine(dish('meal'), quantity: 2)],
      );
      await tapOn(tester, 'Vérifier la création');
      expect(till.created, hasLength(2));
      expect(
        till.created.last.headers['idempotency-key'],
        till.created.first.headers['idempotency-key'],
      );
      expect(till.bench.location, '/suivi/order-1');
      expect(till.bench.cart.items.single.quantity, 2);
      expect(till.bench.personal.saves, 2);
      expect(again.creationAttempt, isNull);
    },
  );

  testWidgets('une autre commande est en suspens : elle se règle d’abord', (
    tester,
  ) async {
    final till = Till(lunch());
    await till.bench.open(tester, checkout);
    till.createRefusals.add(reply('panne', 503));
    await payCash(tester);
    final locks = till.locks;
    await till.bench.open(tester, checkout);
    expect(find.text('Création non confirmée'), findsOneWidget);
    expect(find.text('Choisir le paiement'), findsNothing);
    expect(till.locks, locks);
  });

  testWidgets('rouvrir ; heure limite passée : le serveur en demande une', (
    tester,
  ) async {
    final till = Till(lunch(status: 'LOCKED'));
    await till.bench.open(tester, '/groupe/g1');
    till.bench.server.next.add(
      (_) => reply(
        'L’heure limite est passée : donne-en une nouvelle.',
        400,
        'GROUP_DEADLINE_REQUIRED',
      ),
    );
    await tapOn(tester, find.byTooltip('Options du groupe'));
    await tapOn(tester, 'Rouvrir les ajouts');
    await tapOn(tester, 'Rouvrir');
    await tapOn(tester, find.byType(DropdownButtonFormField<int?>));
    await tapOn(tester, find.text('1 heure').last);
    await tapOn(tester, 'Rouvrir');
    final sent = [
      for (final r in till.bench.server.writes)
        if (r.url.path.endsWith('/reopen')) jsonDecode(r.body),
    ];
    expect(sent, [
      <String, dynamic>{},
      {'expiresInMinutes': 60},
    ]);
  });

  testWidgets('rouvrir quand la plage est passée : dès que possible', (
    tester,
  ) async {
    final till = Till(lunch(status: 'LOCKED', orderId: null));
    await till.bench.open(tester, '/groupe/g1');
    final refusals = ['GROUP_DEADLINE_REQUIRED', 'GROUP_DEADLINE_AFTER_SLOT'];
    final usual = till.bench.server.answer;
    till.bench.server.answer = (r) =>
        r.url.path.endsWith('/reopen') && refusals.isNotEmpty
        ? reply('Refus', 400, refusals.removeAt(0))
        : usual(r);
    await tapOn(tester, find.byTooltip('Options du groupe'));
    await tapOn(tester, 'Rouvrir les ajouts');
    await tapOn(tester, 'Rouvrir');
    expect(find.textContaining('dès que possible'), findsNothing);
    await tapOn(tester, 'Rouvrir');
    expect(find.textContaining('dès que possible'), findsOneWidget);
    await tapOn(tester, 'Rouvrir');
    expect(
      [
        for (final r in till.bench.server.writes)
          if (r.url.path.endsWith('/reopen')) jsonDecode(r.body),
      ],
      [
        <String, dynamic>{},
        {'expiresInMinutes': 30},
        {'expiresInMinutes': 30, 'requestedTime': null},
      ],
    );
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('commande abandonnée : reprendre, puis commander de nouveau', (
    tester,
  ) async {
    final till = Till(
      lunch(status: 'CANCELED', orderId: 'order-0', canResume: true),
    );
    await till.bench.open(tester, '/groupe/g1');
    till.bench.server.next.add((_) {
      till.bench.server.view = lunch(status: 'LOCKED', version: 2);
      return reply(till.bench.server.view);
    });
    await tapOn(tester, 'Reprendre le groupe');
    expect(till.bench.server.writes.first.url.path, endsWith('/g1/reopen'));
    expect(till.bench.location, checkout);
    expect(till.locks, 1);
  });

  testWidgets('organisateur : en attente, payer ; commandé, suivre', (
    tester,
  ) async {
    final till = Till(lunch(status: 'AWAITING_PAYMENT', orderId: 'order-1'));
    await till.bench.open(tester, '/groupe/g1');
    await tapOn(tester, 'Payer la commande');
    expect(till.bench.location, '/paiement?commande=order-1');
    till.bench.server.view = lunch(
      status: 'ORDERED',
      orderId: 'order-1',
      orderStep: 'preparing',
    );
    await till.bench.open(tester, '/groupe/g1');
    expect(find.textContaining('En préparation'), findsOneWidget);
    await tapOn(tester, 'Suivre la commande');
    expect(till.bench.location, '/suivi/order-1');
  });

  testWidgets(
    'participant : l’étape, sans adresse ni bouton ; l’écran de commande lui est fermé',
    (tester) async {
      final till = Till(
        lunch(owner: false, status: 'ORDERED', orderStep: 'on_the_way'),
      );
      await till.bench.open(tester, '/groupe/g1');
      expect(find.textContaining('Livreur en route'), findsOneWidget);
      expect(find.textContaining('Rue des Jardins'), findsNothing);
      expect(find.text('Suivre la commande'), findsNothing);
      till.bench.server.view = lunch(owner: false);
      await till.bench.open(tester, checkout);
      expect(find.text('Réservé à l’organisateur'), findsOneWidget);
      expect(till.locks, 0);
    },
  );

  testWidgets('commande de l’organisateur : plats groupés par prénom', (
    tester,
  ) async {
    Map<String, dynamic> row(String id, String name, String? member) => {
      'id': id,
      'productName': name,
      'imageUrl': '',
      'unitPrice': 3500,
      'quantity': 1,
      'memberName': ?member,
    };
    final till = Till(lunch(status: 'ORDERED', orderId: 'order-1'))
      ..items = [
        row('a', 'Garba royal', 'Koffi'),
        row('b', 'Bissap', 'Koffi'),
        row('c', 'Alloco poisson', 'Awa'),
      ];
    await till.bench.open(tester, '/commande/order-1');
    expect(find.text('Pour Koffi'), findsOneWidget);
    expect(find.text('Pour Awa'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Pour Awa')).dy,
      lessThan(tester.getTopLeft(find.textContaining('Alloco poisson')).dy),
    );
    till.items = [row('a', 'Garba royal', null)];
    await till.bench.open(tester, '/commande/order-1');
    expect(find.textContaining('Pour '), findsNothing);
  });

  testWidgets('320 px et texte à 200 % : la commande tient à l’écran', (
    tester,
  ) async {
    final till = Till(lunch());
    await till.bench.open(
      tester,
      checkout,
      size: const Size(320, 640),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Choisir le paiement'), findsOneWidget);
  });
}
