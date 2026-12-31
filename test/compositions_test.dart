import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/compositions_page.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';

import 'catalog_builder_fixes_test.dart' as f;
import 'fixtures/mock_repositories.dart';

const _sauce = ModifierGroup(
  id: 'sauce',
  title: 'Sauce',
  selection: ModifierSelection.single,
  min: 1,
  max: 1,
  step: 1,
  options: [
    ModifierOption(id: 'tomate', label: 'Tomate', isDefault: true),
    ModifierOption(id: 'arachide', label: 'Arachide', priceDelta: 500),
  ],
);

Product _dish(String id, {String kitchen = 'k1', String? offer = 'garba'}) =>
    Product(
      id: id,
      kitchenId: kitchen,
      offerId: offer,
      name: 'Garba royal',
      shortDescription: '',
      description: '',
      categoryId: 'category',
      basePrice: 3000,
      imageAsset: '',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      configurable: true,
      modifierGroups: const [_sauce],
    );

final _meal = _dish('meal');

const _stale =
    'Cette composition a changé sur un autre appareil. Relis-la avant de la modifier.';

/// Le serveur, réduit à ce que l'écran en attend.
class _Server {
  final rows = <Map<String, dynamic>>[];
  final writes = <http.Request>[];
  final opened = <Uri>[];
  final failures = <int>[];
  bool served = true;
  Completer<void>? gate;
  int _next = 0;

  Map<String, dynamic> add(String name, {Map<String, dynamic>? line}) {
    final row = {
      'id': 'c${++_next}',
      'name': name,
      'productId': 'meal',
      'version': 1,
      'createdAt': '2026-12-31T10:00:00.000Z',
      'updatedAt': '2026-12-31T10:00:00.000Z',
      'line':
          line ??
          {
            'productId': 'meal',
            'variantId': null,
            'variantLabel': null,
            'quantity': 2,
            'productName': 'Garba royal',
            'imageAsset': '',
            'unitBasePrice': 3000,
            'unitPrice': 3500,
            'details': 'Arachide',
            'note': null,
            'preferences': {
              'spiceLevel': 'Doux',
              'tags': <String>[],
              'instructions': 'Bien chaud',
            },
            'removals': <Object>[],
            'modifiers': [
              {
                'groupId': 'sauce',
                'groupTitle': 'Sauce',
                'optionId': 'arachide',
                'optionLabel': 'Arachide',
                'priceDelta': 500,
                'quantity': 1,
              },
            ],
          },
    };
    rows.add(row);
    return row;
  }

  http.Response _send(Object data, [int status = 200]) => http.Response(
    jsonEncode(
      status < 400
          ? {'data': data}
          : {
              'error': {'code': 'ERROR', 'message': data},
            },
    ),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response> call(http.Request r) async {
    if (r.method != 'GET') {
      writes.add(r);
      await gate?.future;
    }
    if (failures.isNotEmpty) return _send('Panne', failures.removeAt(0));
    final id = r.url.pathSegments.last;
    final row = rows.where((row) => row['id'] == id).firstOrNull;
    final body = r.body.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(r.body) as Map<String, dynamic>;
    switch (r.method) {
      case 'GET' when row != null:
        opened.add(r.url);
        return _send({...row, 'served': served});
      case 'GET':
        return _send({'items': rows, 'nextCursor': null});
      case 'POST' when body['sourceId'] != null:
        final source = rows.firstWhere((row) => row['id'] == body['sourceId']);
        return _send(add('${source['name']} (copie)', line: source['line']));
      case 'POST':
        return _send(add(body['name'] as String));
      case 'PUT':
        if (row!['version'] != body['version']) return _send(_stale, 409);
        row['version'] = (row['version'] as int) + 1;
        if (body['name'] != null) row['name'] = body['name'];
        return _send(row);
      default:
        rows.remove(row);
        return _send({'deleted': true});
    }
  }
}

class _Bench {
  final server = _Server();
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  )..isAuthenticated = true;
  late CartController cart;
  late GoRouter router;

  String get location => router.routerDelegate.currentConfiguration.uri.path;

  Future<void> open(
    WidgetTester tester,
    String location, {
    Size size = const Size(390, 2400),
    double scale = 1,
    List<Product>? products,
    GoRouter? appRouter,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(server.call),
    )..accessToken = 'token';
    cart = CartController(
      cart: MockCartRepository(),
      pricing: f.ImmediatePrices(),
    );
    router =
        appRouter ??
        GoRouter(
          initialLocation: location,
          routes: [
            GoRoute(
              path: '${AppRoutes.builder}/:id',
              builder: (_, s) => FoodBuilderPage.fromRoute(s),
            ),
            GoRoute(
              path: AppRoutes.compositions,
              builder: (_, _) => const CompositionsPage(),
            ),
            GoRoute(
              path: AppRoutes.cart,
              builder: (_, _) => const Text('PANIER'),
            ),
            GoRoute(
              path: AppRoutes.login,
              builder: (_, _) => const Text('CONNEXION'),
            ),
            GoRoute(path: '/accueil', builder: (_, _) => const Text('ACCUEIL')),
          ],
        );
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider(
            create: (_) => CatalogController(MockCatalogRepository())
              ..products = products ?? [_meal]
              ..kitchenId = 'k1'
              ..state = LoadState.ready,
          ),
          ChangeNotifierProvider(create: (_) => cart),
          ChangeNotifierProvider.value(value: session),
          Provider<PricingRepository>(create: (_) => f.ImmediatePrices()),
          Provider(create: (_) => CompositionsRepository(api)),
        ],
        child: MaterialApp.router(
          theme: lightTheme,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Map<String, dynamic> _body(http.Request r) =>
    jsonDecode(r.body) as Map<String, dynamic>;

/// Du plat vierge au récapitulatif, sauce arachide.
Future<void> _compose(WidgetTester tester) async {
  await _tap(tester, find.text('Arachide'));
  await _tap(tester, find.text('Continuer'));
}

void main() {
  testWidgets(
    'enregistrer depuis le récapitulatif, puis garder la même fiche',
    (tester) async {
      final bench = _Bench();
      await bench.open(tester, '/food-builder/meal');
      expect(find.text('Enregistrer ma composition'), findsNothing);
      await _compose(tester);
      await _tap(tester, find.text('Enregistrer ma composition'));
      expect(find.widgetWithText(TextField, 'Garba royal'), findsOneWidget);
      // Réponse perdue : même demande, même clé, nom figé.
      bench.server.failures.add(503);
      await tester.enterText(
        find.widgetWithText(TextField, 'Garba royal'),
        '  Mon garba du midi ',
      );
      await _tap(tester, find.text('Enregistrer'));
      await _tap(tester, find.text('Vérifier l’envoi'));
      final [first, second] = bench.server.writes;
      expect(second.body, first.body);
      expect(
        second.headers['Idempotency-Key'],
        first.headers['Idempotency-Key'],
      );
      expect(_body(first)['name'], 'Mon garba du midi');
      expect(_body(first)['line']['modifiers'], [
        {'groupId': 'sauce', 'optionId': 'arachide'},
      ]);
      expect(_body(first)['line'].containsKey('id'), isFalse);
      expect(find.text('Composition enregistrée.'), findsOneWidget);
      expect(find.text('Enregistrer les modifications'), findsOneWidget);
    },
  );

  testWidgets('un nom vide ou trop long n’est pas envoyé', (tester) async {
    final bench = _Bench();
    await bench.open(tester, '/food-builder/meal');
    await _compose(tester);
    await _tap(tester, find.text('Enregistrer ma composition'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Garba royal'),
      '   ',
    );
    await _tap(tester, find.text('Enregistrer'));
    expect(find.text('Donne-lui un nom de 1 à 60 caractères.'), findsOneWidget);
    expect(bench.server.writes, isEmpty);
  });

  testWidgets('liste : erreur, nouvel essai, puis vide', (tester) async {
    final bench = _Bench();
    bench.server.failures.add(503);
    await bench.open(tester, AppRoutes.compositions);
    expect(find.text('Réessayer'), findsOneWidget);
    await _tap(tester, find.text('Réessayer'));
    expect(find.text('Aucune composition'), findsOneWidget);
  });

  testWidgets('renommer, dupliquer, supprimer après confirmation', (
    tester,
  ) async {
    final bench = _Bench()..server.add('Mon garba');
    await bench.open(tester, AppRoutes.compositions);
    expect(find.text('Garba royal'), findsOneWidget);
    expect(find.text('Arachide'), findsOneWidget);
    final menu = find.byTooltip('Actions pour Mon garba');
    await _tap(tester, menu);
    await _tap(tester, find.text('Renommer'));
    await tester.enterText(find.widgetWithText(TextField, 'Mon garba'), 'Midi');
    await _tap(tester, find.text('Enregistrer'));
    expect(_body(bench.server.writes.last), {'version': 1, 'name': 'Midi'});
    await _tap(tester, find.byTooltip('Actions pour Midi'));
    await _tap(tester, find.text('Dupliquer'));
    expect(find.text('Midi (copie)'), findsOneWidget);
    await _tap(tester, find.byTooltip('Actions pour Midi'));
    await _tap(tester, find.text('Supprimer'));
    expect(bench.server.rows, hasLength(2));
    await _tap(tester, find.text('Supprimer'));
    expect(bench.server.rows.single['name'], 'Midi (copie)');
    expect(find.text('Midi'), findsNothing);
  });

  testWidgets('modifiée ailleurs : la liste est relue et le refus est dit', (
    tester,
  ) async {
    final bench = _Bench();
    final row = bench.server.add('Mon garba');
    await bench.open(tester, AppRoutes.compositions);
    row
      ..['version'] = 2
      ..['name'] = 'Changé ailleurs';
    await _tap(tester, find.byTooltip('Actions pour Mon garba'));
    await _tap(tester, find.text('Renommer'));
    await _tap(tester, find.text('Enregistrer'));
    expect(find.textContaining('changé sur un autre appareil'), findsOneWidget);
    expect(find.text('Changé ailleurs'), findsOneWidget);
  });

  testWidgets(
    'ouvrir : récapitulatif prérempli, puis nouvelle ligne au panier',
    (tester) async {
      final bench = _Bench()..server.add('Mon garba');
      await bench.open(tester, AppRoutes.compositions);
      await _tap(tester, find.text('Ouvrir'));
      expect(bench.server.opened.single.queryParameters, {'kitchenId': 'k1'});
      expect(find.text('Vérifie ta composition'), findsOneWidget);
      expect(find.text('Arachide'), findsOneWidget);
      expect(find.text('Bien chaud'), findsOneWidget);
      await _tap(tester, find.text('Ajouter au panier'));
      expect(find.text('PANIER'), findsOneWidget);
      final item = bench.cart.items.single;
      expect((item.quantity, item.unitPrice), (2, 3500));
      expect(bench.server.writes, isEmpty);
    },
  );

  testWidgets('enregistrer les modifications, deux fois de suite', (
    tester,
  ) async {
    final bench = _Bench()..server.add('Mon garba');
    await bench.open(tester, '/food-builder/meal?composition=c1');
    await _tap(tester, find.text('Enregistrer les modifications'));
    await _tap(tester, find.text('Enregistrer les modifications'));
    expect(bench.server.writes.map((r) => _body(r)['version']), [1, 2]);
    expect(_body(bench.server.writes.first).containsKey('name'), isFalse);
    bench.server.rows.single['version'] = 9;
    await _tap(tester, find.text('Enregistrer les modifications'));
    expect(find.textContaining('changé sur un autre appareil'), findsOneWidget);
  });

  testWidgets('plat non proposé ici : c’est dit, la composition est gardée', (
    tester,
  ) async {
    final bench = _Bench()..server.add('Mon garba');
    bench.server.served = false;
    await bench.open(tester, '/food-builder/meal?composition=c1');
    expect(
      find.textContaining('n’est pas proposé pour ton adresse'),
      findsOneWidget,
    );
    expect(bench.server.rows, hasLength(1));
  });

  testWidgets('ouverture en échec : nouvel essai', (tester) async {
    final bench = _Bench()..server.add('Mon garba');
    bench.server.failures.add(503);
    await bench.open(tester, '/food-builder/meal?composition=c1');
    await _tap(tester, find.text('Réessayer'));
    expect(find.text('Vérifie ta composition'), findsOneWidget);
  });

  testWidgets('invité : connexion, puis ses choix sont toujours là', (
    tester,
  ) async {
    final bench = _Bench();
    bench.session.isAuthenticated = false;
    await bench.open(tester, '/food-builder/meal');
    await _compose(tester);
    await _tap(tester, find.text('Enregistrer ma composition'));
    expect(find.text('CONNEXION'), findsOneWidget);
    expect(bench.server.writes, isEmpty);
    // La connexion reconstruit tout l'arbre privé.
    bench.session.isAuthenticated = true;
    await bench.open(tester, bench.session.returnLocation!);
    expect(find.text('Vérifie ta composition'), findsOneWidget);
    expect(find.text('Arachide'), findsOneWidget);
    await _tap(tester, find.text('Enregistrer ma composition'));
    await _tap(tester, find.text('Enregistrer'));
    expect(bench.server.rows, hasLength(1));
    expect(bench.session.pendingComposition, isNull);
  });

  testWidgets('vrai routeur : la connexion ramène aux choix gardés', (
    tester,
  ) async {
    final bench = _Bench();
    bench.session.isAuthenticated = false;
    await bench.open(tester, '/food-builder/meal');
    await _compose(tester);
    await _tap(tester, find.text('Enregistrer ma composition'));
    bench.session
      ..isAuthenticated = true
      ..user = await MockAuthRepository().fetchCurrentUser();
    await bench.open(
      tester,
      AppRoutes.login,
      appRouter: AppRouter.createRouter(
        session: bench.session,
        initialLocation: AppRoutes.login,
      ),
    );
    expect(bench.location, '/food-builder/meal');
    expect(find.text('Vérifie ta composition'), findsOneWidget);
    expect(find.text('Arachide'), findsOneWidget);
  });

  testWidgets('invité dont l’adresse dépend d’une autre cuisine', (
    tester,
  ) async {
    for (final linked in [true, false]) {
      final bench = _Bench();
      bench.session.isAuthenticated = false;
      await bench.open(tester, '/food-builder/meal');
      await _compose(tester);
      await _tap(tester, find.text('Enregistrer ma composition'));
      bench.session.isAuthenticated = true;
      await bench.open(
        tester,
        bench.session.returnLocation!,
        products: [
          _dish('twin', kitchen: 'k2', offer: linked ? 'garba' : null),
        ],
      );
      if (linked) {
        expect(find.text('Vérifie ta composition'), findsOneWidget);
        await _tap(tester, find.text('Enregistrer ma composition'));
        await _tap(tester, find.text('Enregistrer'));
        expect(_body(bench.server.writes.single)['line']['productId'], 'twin');
      } else {
        expect(find.textContaining('n’a pas été enregistrée'), findsOneWidget);
        expect(find.textContaining('sont conservées'), findsNothing);
      }
    }
  });

  testWidgets('la fenêtre du nom reste ouverte pendant l’envoi', (
    tester,
  ) async {
    final bench = _Bench()..server.gate = Completer<void>();
    await bench.open(tester, '/food-builder/meal');
    await _compose(tester);
    await _tap(tester, find.text('Enregistrer ma composition'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Envoi…'), findsOneWidget);
    bench.server.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Composition enregistrée.'), findsOneWidget);
  });

  testWidgets('320 px et texte à 200 % : liste et récapitulatif tiennent', (
    tester,
  ) async {
    final bench = _Bench()
      ..server.add('Mon garba du midi avec un nom vraiment très long ici');
    for (final location in [
      AppRoutes.compositions,
      '/food-builder/meal?composition=c1',
    ]) {
      await bench.open(tester, location, size: const Size(320, 3000), scale: 2);
      expect(tester.takeException(), isNull, reason: location);
    }
  });
}
