// « Compose ton plat » à l'écran : assiette vivante, rupture, brouillon, duplication et budget.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/budget_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/builder_drafts.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/budget/budget_page.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/builder/food_builder_page.dart';
import 'package:miadounou/features/builder/widgets/plate_preview.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'catalog_builder_fixes_test.dart' show ImmediatePrices;
import 'corrections_ui_test.dart' as visual;
import 'fixtures/compose_plate.dart';
import 'fixtures/mock_repositories.dart';

const _zone = DeliveryZone(
  id: 'zone',
  name: 'Habitat',
  city: 'Yamoussoukro',
  served: true,
  deliveryFee: 300,
  etaMinutes: 30,
  kitchenId: 'kitchen',
);

/// Zone photographiée par `compose_plate_capture_test.dart`.
final screenKey = GlobalKey();

class Bench {
  Bench(this.cart, this.router, this.requests, this.drafts);
  final CartController cart;
  final GoRouter router;
  final List<Map<String, dynamic>> requests;
  final BuilderDrafts drafts;
}

Future<Bench> pumpApp(
  WidgetTester t, {
  Product? product,
  String location = '/food-builder/plate',
  double width = 390,
  double height = 844,
  double textScale = 1,
  bool reduceMotion = false,
  BuilderDrafts? drafts,
  List<CartItem> lines = const [],
  Object? Function(Map<String, dynamic> body)? budget,
}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final catalog = CatalogController(MockCatalogRepository())
    ..products = [product ?? plateProduct()]
    ..kitchenId = 'kitchen'
    ..state = LoadState.ready;
  final cart = CartController(
    cart: MockCartRepository(),
    pricing: ImmediatePrices(),
  );
  await cart.init();
  for (final line in lines) {
    await cart.addItem(line);
  }
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  )..setZone(_zone);
  final requests = <Map<String, dynamic>>[];
  final api = HttpApiClient(
    baseUrl: 'https://api.example.test/api/v1',
    client: MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      requests.add(body);
      return http.Response(
        jsonEncode({'data': budget!(body)}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: '/food-builder/:id',
        builder: (_, s) => FoodBuilderPage.fromRoute(s),
      ),
      GoRoute(path: '/panier', builder: (_, _) => const CartPage()),
      GoRoute(path: '/budget', builder: (_, _) => const BudgetPage()),
      GoRoute(path: '/adresses', builder: (_, _) => const Text('ADRESSES')),
      GoRoute(path: '/accueil', builder: (_, _) => const Text('ACCUEIL')),
    ],
  );
  final kept = drafts ?? BuilderDrafts();
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: catalog),
        ChangeNotifierProvider.value(value: cart),
        ChangeNotifierProvider.value(value: session),
        Provider.value(value: BudgetRepository(api)),
        Provider.value(value: kept),
      ],
      child: MaterialApp.router(
        theme: lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reduceMotion,
          ),
          child: RepaintBoundary(key: screenKey, child: child),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return Bench(cart, router, requests, kept);
}

FoodBuilderController builderOf(WidgetTester t) =>
    Provider.of<FoodBuilderController>(
      t.element(find.byType(PlatePreview)),
      listen: false,
    );

Future<void> tapOn(WidgetTester t, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(finder.first);
  await t.pumpAndSettle();
  await t.tap(finder.first);
  await t.pumpAndSettle();
}

CartItem plateLine(Map<String, dynamic> choices, {int quantity = 1}) =>
    (FoodBuilderController(plateProduct())
          ..compose(choices)
          ..setQuantity(quantity))
        .buildCartItem();

Map<String, dynamic> suggestionJson(CartItem item, {int fee = 300}) => {
  'productId': item.productId,
  'productName': item.productName,
  'variantId': null,
  'modifiers': item.modifiers
      .map((m) => {...m.toJson(), 'lineDelta': m.lineDelta})
      .toList(),
  'servings': item.servings.map((s) => s.toJson()).toList(),
  'details': item.summaryLine,
  'allergens': item.allergens,
  'unitPrice': item.unitPrice,
  'quantity': item.quantity,
  'subtotal': item.lineTotal,
  'total': item.lineTotal + fee,
  'remaining': 2500 - item.lineTotal - fee,
  'cartTotal': null,
  'recommended': true,
};

Map<String, dynamic> budgetAnswer({
  List<Object?> suggestions = const [],
  Object? cheapest,
  bool complete = true,
}) => {
  'budget': 2500,
  'plates': 1,
  'deliveryIncluded': true,
  'deliveryFee': 300,
  'kitchenId': 'kitchen',
  'cart': null,
  'suggestions': suggestions,
  'cheapest': cheapest,
  'complete': complete,
  'couponsApplied': false,
};

void main() {
  setUpAll(() => visual.fonts(force: true));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('assiette vivante', () {
    testWidgets(
      'le mélange montre deux bases, un supplément compte ses unités, un retrait efface',
      (t) async {
        await pumpApp(t);
        final b = builderOf(t)
          ..compose({...plateChoices, 'oeuf': 2, 'arachide': 1});
        await t.pumpAndSettle();
        Finder on(String label) => find.descendant(
          of: find.byType(PlatePreview),
          matching: find.bySemanticsLabel(RegExp(label)),
        );
        expect(on('^Attiéké, 150 g'), findsOneWidget);
        expect(on('^Alloco, 150 g'), findsOneWidget);
        expect(on('^2× Œuf'), findsOneWidget);
        expect(on('^Sauce arachide, à part'), findsOneWidget);
        b.pick('oeuf', 0);
        await t.pumpAndSettle();
        expect(on('Œuf'), findsNothing);
      },
    );

    testWidgets('photo lente ou introuvable : le nom reste sur l’assiette', (
      t,
    ) async {
      await pumpApp(
        t,
        product: plateProduct(
          (j) => optionJson(j, 'poulet')['imageUrl'] =
              'https://images.example.test/absente.png',
        ),
      );
      builderOf(t).compose(plateChoices);
      final name = find.descendant(
        of: find.byType(PlatePreview),
        matching: find.text('Poulet braisé'),
      );
      await t.pump();
      expect(name, findsOneWidget, reason: 'pendant le chargement');
      await t.pumpAndSettle();
      expect(name, findsOneWidget, reason: 'après l’échec');
    });

    testWidgets('toucher un élément mène à son étape', (t) async {
      await pumpApp(t);
      final b = builderOf(t)..compose(plateChoices);
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(PlatePreview),
          matching: find.bySemanticsLabel(RegExp('^Poulet braisé')),
        ),
      );
      await t.pumpAndSettle();
      expect(b.stepIndex, 1);
    });

    testWidgets('elle se réduit au défilement et chaque cible garde 48 dp', (
      t,
    ) async {
      await pumpApp(t, width: 320, height: 640);
      builderOf(t).compose({...plateChoices, 'oeuf': 1, 'arachide': 1});
      await t.pumpAndSettle();
      for (final e
          in find
              .descendant(
                of: find.byType(PlatePreview),
                matching: find.byType(InkResponse),
              )
              .evaluate()) {
        expect(e.size!.shortestSide, greaterThanOrEqualTo(48));
      }
      final tall = t.getSize(find.byType(PlatePreview)).height;
      await t.drag(find.byType(ListView).first, const Offset(0, -200));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(PlatePreview)).height, lessThan(tall));
    });
  });

  testWidgets('sauce masquée : expliquée, annulable', (t) async {
    await pumpApp(t);
    final b = builderOf(t)
      ..compose({'attieke': 1, 'normale': 1, 'poisson': 1, 'moutarde': 1})
      ..goTo(1);
    await t.pumpAndSettle();
    await tapOn(t, find.text('Poulet braisé'));
    expect(find.textContaining('Sauce moutarde'), findsWidgets);
    await tapOn(t, find.text('Annuler ce changement'));
    expect(b.allSelectedOptionIds, containsAll(['poisson', 'moutarde']));
  });

  testWidgets(
    'rupture : le remplaçant est proposé avec son écart, puis choisi',
    (t) async {
      final line = plateLine(plateChoices);
      final bench = await pumpApp(
        t,
        product: plateProduct(
          (j) => optionJson(j, 'poulet')['available'] = false,
        ),
        lines: [line],
        location: '/food-builder/plate?cartItemId=${line.id}',
      );
      final b = builderOf(t)..goTo(1);
      await t.pumpAndSettle();
      expect(find.textContaining('Poulet braisé'), findsWidgets);
      expect(b.allSelectedOptionIds, contains('poulet'));
      await tapOn(t, find.textContaining('Poisson grillé (+ 200 FCFA)'));
      expect(b.allSelectedOptionIds, contains('poisson'));
      expect(
        bench.cart.items.single.summaryLine,
        contains('Poulet'),
        reason: 'rien n’est enregistré sans valider',
      );
    },
  );

  group('brouillon', () {
    testWidgets(
      'fermer puis rouvrir retrouve les choix, et « Recommencer » les oublie',
      (t) async {
        final drafts = BuilderDrafts();
        await pumpApp(t, drafts: drafts);
        builderOf(t)
          ..compose({...plateChoices, 'oeuf': 2})
          ..goTo(2);
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox());
        // Une nouvelle ouverture de l'app relit le téléphone.
        final reopened = BuilderDrafts();
        await reopened.load();
        await pumpApp(t, drafts: reopened);
        expect(
          builderOf(t).selectedModifiers.map((m) => (m.optionId, m.quantity)),
          contains(('oeuf', 2)),
        );
        expect(builderOf(t).stepIndex, 2);
        await tapOn(t, find.text('Recommencer'));
        expect(builderOf(t).allSelectedOptionIds, isNot(contains('oeuf')));
        expect(reopened.current, isNull);
      },
    );

    testWidgets(
      'ajouter au panier efface le brouillon ; deux touches ne font qu’une ligne',
      (t) async {
        final bench = await pumpApp(t);
        builderOf(t)
          ..compose(plateChoices)
          ..goTo(4);
        await t.pumpAndSettle();
        await t.tap(find.text('Ajouter au panier'));
        await t.tap(find.text('Ajouter au panier'), warnIfMissed: false);
        await t.pumpAndSettle();
        expect(bench.cart.items.single.quantity, 1);
        expect(bench.drafts.current, isNull);
      },
    );

    testWidgets(
      'un retrait disparu reste à confirmer après fermeture du brouillon',
      (t) async {
        final builder = FoodBuilderController(plateProduct())
          ..compose(plateChoices)
          ..toggleRemoval('oignon_cru');
        final line = builder.buildCartItem();
        final gone = plateProduct((j) => j['removableIngredients'] = []);
        final drafts = BuilderDrafts();
        Future<void> open() => pumpApp(
          t,
          product: gone,
          drafts: drafts,
          lines: [line],
          location: '/food-builder/plate?cartItemId=${line.id}',
        );
        await open();
        expect(builderOf(t).needsRemovalConfirmation, isTrue);
        builderOf(t).goTo(2);
        await t.pumpAndSettle();
        await t.pumpWidget(const SizedBox());
        final reopened = BuilderDrafts();
        await reopened.load();
        expect(reopened.current!.lostRemovals, ['Oignon']);
        await open();
        expect(builderOf(t).lostRemovals, ['Oignon']);
        expect(builderOf(t).needsRemovalConfirmation, isTrue);
        builderOf(t).confirmLostRemovals();
        await t.pumpWidget(const SizedBox());
        await open();
        expect(
          builderOf(t).needsRemovalConfirmation,
          isFalse,
          reason: 'déjà confirmé',
        );
      },
    );

    testWidgets('la quantité changée au panier l’emporte sur le brouillon', (
      t,
    ) async {
      final drafts = BuilderDrafts();
      final line = plateLine(plateChoices);
      final location = '/food-builder/plate?cartItemId=${line.id}';
      await pumpApp(t, drafts: drafts, lines: [line], location: location);
      builderOf(t).goTo(2);
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      await pumpApp(
        t,
        drafts: drafts,
        lines: [line.copyWith(quantity: 3)],
        location: location,
      );
      expect(builderOf(t).stepIndex, 2);
      expect(builderOf(t).quantity, 3);
      builderOf(t).setQuantity(5);
      await t.pumpWidget(const SizedBox());
      await pumpApp(
        t,
        drafts: drafts,
        lines: [line.copyWith(quantity: 3)],
        location: location,
      );
      expect(builderOf(t).quantity, 5, reason: 'panier inchangé depuis');
    });

    testWidgets('ajouter un autre plat garde le brouillon en cours', (t) async {
      final drafts = BuilderDrafts();
      final other = BuilderDraft(
        item: CartItem.fromJson({
          ...plateLine(plateChoices).toJson(),
          'productId': 'autre',
        }),
        step: 1,
      );
      final bench = await pumpApp(t, drafts: drafts);
      builderOf(t)
        ..compose(plateChoices)
        ..goTo(4);
      await t.pumpAndSettle();
      await drafts.save(other);
      await tapOn(t, find.text('Ajouter au panier'));
      expect(bench.cart.items, hasLength(1));
      expect(drafts.current, same(other));
    });
  });

  testWidgets(
    '« Dupliquer et modifier » ouvre une copie et garde la première ligne',
    (t) async {
      final bench = await pumpApp(
        t,
        lines: [plateLine(plateChoices, quantity: 2)],
        location: '/panier',
      );
      await tapOn(t, find.byTooltip('Dupliquer et modifier'));
      final b = builderOf(t);
      expect(b.original, isNull);
      expect(b.quantity, 1);
      b.pick('crudites', 0);
      await t.pumpAndSettle();
      await t.tap(find.text('Ajouter au panier'));
      await t.pumpAndSettle();
      expect(bench.cart.items.map((i) => (i.quantity, i.unitPrice)), [
        (2, 2200),
        (1, 2000),
      ]);
    },
  );

  group('budget', () {
    testWidgets('la demande couvre tout, rien n’entre au panier sans accord', (
      t,
    ) async {
      final bench = await pumpApp(
        t,
        location: '/budget',
        budget: (_) => budgetAnswer(
          suggestions: [suggestionJson(plateLine(plateChoices))],
        ),
      );
      await t.enterText(find.byType(TextField).first, '2500');
      await tapOn(t, find.text('Trouver mes assiettes'));
      expect(bench.requests.single, containsPair('budget', 2500));
      expect(bench.requests.single, containsPair('zoneId', 'zone'));
      expect(bench.requests.single, containsPair('deliveryIncluded', true));
      expect(find.textContaining('150 g Attiéké'), findsOneWidget);
      expect(find.textContaining('2 500 FCFA'), findsWidgets);
      expect(bench.cart.items, isEmpty);
      await tapOn(t, find.text('Voir et ajuster'));
      final b = builderOf(t);
      expect(b.unitPrice, 2200);
      expect(b.remaining, 0);
      b.pick('oeuf');
      await t.pumpAndSettle();
      expect(b.remaining, -200);
      expect(
        find.textContaining('Dépasse ton budget de 200 FCFA'),
        findsOneWidget,
      );
      expect(
        b.allSelectedOptionIds,
        contains('oeuf'),
        reason: 'aucun changement automatique',
      );
      await tapOn(t, find.textContaining('Retirer Œuf'));
      expect(b.remaining, 0);
    });

    testWidgets('garder la protéine relance avec ce choix', (t) async {
      final bench = await pumpApp(
        t,
        location: '/budget',
        budget: (_) => budgetAnswer(
          suggestions: [suggestionJson(plateLine(plateChoices))],
        ),
      );
      await t.enterText(find.byType(TextField).first, '2500');
      await tapOn(t, find.text('Trouver mes assiettes'));
      await tapOn(t, find.text('Garder Poulet braisé'));
      expect(bench.requests.last['lockedOptionIds'], ['poulet']);
    });

    testWidgets(
      'rien dans le budget : le manque exact, et l’honnêteté d’une recherche partielle',
      (t) async {
        var complete = true;
        await pumpApp(
          t,
          location: '/budget',
          budget: (_) => budgetAnswer(
            cheapest: {
              ...suggestionJson(plateLine(plateChoices)),
              'remaining': -500,
            },
            complete: complete,
          ),
        );
        await t.enterText(find.byType(TextField).first, '2000');
        await tapOn(t, find.text('Trouver mes assiettes'));
        expect(find.textContaining('500 FCFA de plus'), findsOneWidget);
        expect(find.textContaining('pas pu tout essayer'), findsNothing);
        complete = false;
        await tapOn(t, find.text('Trouver mes assiettes'));
        expect(find.textContaining('pas pu tout essayer'), findsOneWidget);
      },
    );
  });

  for (final width in [320.0, 390.0, 430.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'tout le parcours tient à ${width.toInt()} px, texte ×$scale, sans photo',
        (t) async {
          await pumpApp(
            t,
            width: width,
            height: 760,
            textScale: scale,
            reduceMotion: true,
          );
          final b = builderOf(t)
            ..compose({...plateChoices, 'oeuf': 3, 'arachide': 1});
          await t.pumpAndSettle();
          for (var step = 0; step < b.totalSteps; step++) {
            b.goTo(step);
            await t.pumpAndSettle();
            for (var i = 0; i < 6; i++) {
              await t.drag(find.byType(ListView).first, const Offset(0, -350));
              await t.pumpAndSettle();
            }
            expect(t.takeException(), isNull, reason: 'étape $step');
          }
          expect(b.isComplete, isTrue);
        },
      );
      testWidgets('le budget tient à ${width.toInt()} px, texte ×$scale', (
        t,
      ) async {
        await pumpApp(
          t,
          width: width,
          textScale: scale,
          location: '/budget',
          budget: (_) => budgetAnswer(
            suggestions: [
              suggestionJson(plateLine({...plateChoices, 'arachide': 1})),
            ],
          ),
        );
        await t.enterText(find.byType(TextField).first, '2500');
        await tapOn(t, find.text('Trouver mes assiettes'));
        await tapOn(t, find.text('Voir et ajuster'));
        expect(t.takeException(), isNull);
      });
    }
  }
}
