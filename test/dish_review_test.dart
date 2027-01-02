import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/repositories/catalog_decoder.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/reviews_repository.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/catalog/product_detail_page.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';
import 'package:miadounou/features/support/reviews_page.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';

import 'fixtures/api_fixtures.dart';
import 'fixtures/mock_repositories.dart';

http.Response _ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _review(int rating, {String comment = '', String? dish}) =>
    {
      'id': 'r$rating',
      'orderId': 'order-1',
      'lineId': dish == null ? '' : 'a',
      'productName': dish,
      'rating': rating,
      'comment': comment,
      'status': 'PENDING',
      'createdAt': '2026-12-31T10:00:00.000Z',
      'author': 'Client vérifié',
    };

Map<String, dynamic> _order({
  Map<String, dynamic>? review,
  bool flags = true,
}) => {
  'id': 'order-1',
  'status': 'COMPLETED',
  'paymentStatus': 'SUCCEEDED',
  'paymentMethod': 'saspay',
  'productionStatus': 'HANDED_OFF',
  'deliveryStatus': 'DELIVERED',
  'customerStatus': 'delivered',
  'subtotal': 2000,
  'items': [
    for (final id in ['ligne a', 'b'])
      {
        'id': id,
        'productId': 'p-$id',
        'productName': 'Plat $id',
        'unitPrice': 1000,
        'quantity': 1,
        if (flags) ...{
          'reviewable': id == 'ligne a' && review == null,
          'review': id == 'ligne a' ? review : null,
        },
      },
  ],
};

void _view(WidgetTester tester, [double width = 390]) {
  tester.view.physicalSize = Size(width, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

HttpApiClient _api(Future<http.Response> Function(http.Request) handler) =>
    HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(handler),
    )..accessToken = 'token';

Future<OrderController> _openOrder(
  WidgetTester tester,
  HttpApiClient api, {
  double scale = 1,
}) async {
  final orders = OrderController(HttpOrderRepository(api));
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => orders),
        Provider(create: (_) => ReviewsRepository(api)),
      ],
      child: MaterialApp(
        theme: lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const OrderDetailPage(orderId: 'order-1'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return orders;
}

void main() {
  testWidgets('noter un plat livré, sans commentaire, une seule fois', (
    tester,
  ) async {
    _view(tester);
    final sent = <http.Request>[];
    final orders = await _openOrder(
      tester,
      _api((r) async {
        if (r.method == 'POST') {
          sent.add(r);
          if (sent.length == 1) return http.Response('{}', 503);
          return _ok(_review(4, dish: 'Plat ligne a'));
        }
        if (r.url.path.endsWith('/orders')) {
          return _ok({
            'items': [_order(flags: false)],
          });
        }
        return _ok(
          _order(
            review: sent.length > 1 ? {'rating': 4, 'status': 'PENDING'} : null,
          ),
        );
      }),
    );
    expect(find.text('Noter ce plat'), findsOneWidget);
    // La liste des commandes ne porte pas les notes : elle n'efface rien.
    await orders.load();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Noter ce plat'));
    await tester.pumpAndSettle();
    expect(find.text('Plat ligne a'), findsWidgets);
    await tester.tap(find.text('Envoyer ma note'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Choisis une note de 1 à 5 étoiles.'), findsOneWidget);
    await tester.tap(find.byTooltip('4 étoiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer ma note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vérifier l’envoi'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(
      sent.first.url.path,
      '/api/v1/orders/order-1/items/ligne%20a/review',
    );
    expect(jsonDecode(sent.first.body), {'rating': 4, 'comment': ''});
    expect(sent.last.body, sent.first.body);
    expect(
      sent.last.headers['Idempotency-Key'],
      sent.first.headers['Idempotency-Key'],
    );
    expect(find.text('Noter ce plat'), findsNothing);
    expect(find.text('Ta note : 4 sur 5, en attente'), findsOneWidget);
    expect(find.text('Laisser un avis'), findsOneWidget);
  });

  testWidgets('note déjà donnée ailleurs : le refus est dit et l’écran relu', (
    tester,
  ) async {
    _view(tester);
    var posted = false;
    await _openOrder(
      tester,
      _api((r) async {
        if (r.method == 'POST') {
          posted = true;
          return http.Response(
            jsonEncode({
              'error': {'code': 'CONFLICT', 'message': 'Déjà noté'},
            }),
            409,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return _ok(
          _order(review: posted ? {'rating': 2, 'status': 'PUBLISHED'} : null),
        );
      }),
    );
    await tester.tap(find.text('Noter ce plat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('4 étoiles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer ma note'));
    await tester.pumpAndSettle();
    expect(find.text('Tu as déjà noté ce plat.'), findsOneWidget);
    expect(find.text('Ta note : 2 sur 5, publiée'), findsOneWidget);
  });

  testWidgets('320 px et texte à 200 % : la feuille ne déborde pas', (
    tester,
  ) async {
    _view(tester, 320);
    await _openOrder(tester, _api((_) async => _ok(_order())), scale: 2);
    await tester.scrollUntilVisible(find.text('Noter ce plat'), 200);
    await tester.tap(find.text('Noter ce plat'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('5 étoiles'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Map<String, dynamic> dish(Object? rating) => {
    'id': 'p',
    'name': 'Attiéké',
    'basePriceMinor': 1000,
    'currency': 'XOF',
    'available': true,
    'configurable': false,
    'prepMinutes': 20,
    'createdAt': '2026-12-01T00:00:00.000Z',
    'updatedAt': '2026-12-01T00:00:00.000Z',
    'rating': rating,
  };

  test('la moyenne est lue telle que le serveur la donne', () {
    final rated = decodeCatalogProduct(dish({'average': 4.6, 'count': 12}));
    expect((rated.rating!.average, rated.rating!.count), (4.6, 12));
    expect(rated.copyWith(available: false).rating, same(rated.rating));
    for (final absent in [
      null,
      {'average': 0, 'count': 0},
      'x',
    ]) {
      expect(decodeCatalogProduct(dish(absent)).rating, isNull);
    }
  });

  testWidgets('fiche : étoiles et avis publiés, rien tant qu’il n’y en a pas', (
    tester,
  ) async {
    _view(tester);
    final asked = <Uri>[];
    final api = _api((r) async {
      asked.add(r.url);
      return _ok({
        'items': [_review(5, comment: 'Très bon'), _review(4)],
        'nextCursor': null,
      });
    });
    Future<void> show(Product product) async {
      final catalog = CatalogController(MockCatalogRepository())
        ..products = [product]
        ..state = LoadState.ready;
      await tester.pumpWidget(
        MultiProvider(
          key: UniqueKey(),
          providers: [
            ChangeNotifierProvider(create: (_) => catalog),
            Provider(create: (_) => ReviewsRepository(api)),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: const ProductDetailPage(productId: 'p'),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(decodeCatalogProduct(dish(null)));
    expect(find.byIcon(Icons.star), findsNothing);
    await show(decodeCatalogProduct(dish({'average': 4.6, 'count': 12})));
    await tester.tap(find.text('4,6 (12 avis)'));
    await tester.pumpAndSettle();
    expect(asked.single.queryParameters['productId'], 'p');
    expect(find.text('Très bon'), findsOneWidget);
    expect(find.textContaining('5/5'), findsOneWidget);
    expect(find.textContaining('4/5'), findsOneWidget);
  });

  testWidgets('« Mes avis » nomme le plat noté', (tester) async {
    _view(tester);
    final api = _api(
      (r) async => _ok({
        'items': r.url.path.endsWith('/me/reviews')
            ? [
                _review(4, dish: 'Poulet braisé'),
                _review(2, comment: 'Livraison lente'),
              ]
            : [],
        'nextCursor': null,
      }),
    );
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    )..isAuthenticated = true;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => session),
          ChangeNotifierProvider(
            create: (_) => OrderController(HttpOrderRepository(api)),
          ),
          Provider(create: (_) => ReviewsRepository(api)),
        ],
        child: MaterialApp(theme: lightTheme, home: const ReviewsPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mes avis'));
    await tester.tap(find.text('Mes avis'));
    await tester.pumpAndSettle();
    expect(find.text('Poulet braisé'), findsOneWidget);
    expect(find.text('Commande entière'), findsOneWidget);
  });
}
