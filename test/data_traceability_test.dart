import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/builder/food_builder_controller.dart';
import 'package:miadounou/features/catalog/product_detail_page.dart';
import 'package:miadounou/features/catalog/catalog_page.dart';
import 'package:miadounou/features/cart/quick_add_sheet.dart';
import 'package:miadounou/features/cart/cart_page.dart';
import 'package:miadounou/features/home/home_page.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';
import 'package:miadounou/shared/widgets/data_notices.dart';
import 'package:miadounou/theme.dart';

import 'fixtures/api_fixtures.dart';
import 'corrections_ui_test.dart' as visual;

Map<String, dynamic> productJson() => Map<String, dynamic>.from(
  completeApiFixture({
    'id': 'product',
    'name': 'Plat synthétique',
    'description': 'Fixture de non-régression.',
    'basePriceMinor': 2500,
    'imageUrl': '',
    'kitchenId': 'k1',
    'category': {'id': 'cat', 'name': 'Catégorie', 'slug': 'cat'},
    'metadata': {
      'stockStatus': 'TEST_DATA',
      'priceStatus': 'CONFIRMED',
      'allergensStatus': 'UNVERIFIED',
      'reviewRequired': true,
    },
  }),
);
http.Response response(dynamic value, {int status = 200}) => http.Response(
  jsonEncode({'data': value}),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
HttpCatalogRepository repository(MockClient client) => HttpCatalogRepository(
  baseUrl: 'https://api.example.test/api/v1',
  client: client,
);
Map<String, dynamic> orderJson() => Map<String, dynamic>.from(
  completeApiFixture({
    'id': 'order',
    'items': [],
    'status': 'CREATED',
    'paymentStatus': 'PENDING',
    'productionStatus': 'NOT_STARTED',
    'deliveryStatus': 'UNASSIGNED',
    'subtotal': 1000,
    'deliveryFee': 500,
    'serviceFee': 0,
    'discount': 0,
    'total': 1500,
  }),
);
HttpApiClient api(MockClient client) =>
    HttpApiClient(baseUrl: 'https://api.example.test/api/v1', client: client)
      ..accessToken = 'synthetic-token';
Future<Product> product() async => (await repository(
  MockClient((_) async => response([productJson()])),
).fetchProducts()).single;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => visual.fonts(force: true));
  setUp(() {
    final cache = Directory('/tmp/express-traceability-fonts')
      ..createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => cache.path,
        );
  });
  test(
    'HTTP product provenance survives local serialization and cart creation',
    () async {
      final p = await product();
      final restored = Product.fromJson(p.toJson());
      expect(restored.provenance.isTest, isTrue);
      expect(restored.provenance.allergensVerified, isFalse);
      final item = CartItem.fromBuilder(
        id: 'line',
        product: restored,
        variant: null,
        modifiers: [],
        quantity: 1,
      );
      expect(
        CartItem.fromJson(item.toJson()).provenance.stockStatus,
        'TEST_DATA',
      );
      expect(item.kitchenId, 'k1');
      expect(const DataProvenance().priceStatus, isNull);
    },
  );
  test('incomplete, fractional, malformed and missing availability products are rejected', () async {
    for (final row in [
      {'id': 'bad', 'name': 'Incomplete'},
      {...productJson(), 'basePriceMinor': 2.5},
      {...productJson()}..remove('available'),
      {...productJson(), 'modifierGroups': {}},
      {...productJson(), 'createdAt': 'not-a-date'},
      {...productJson(), 'createdAt': '2026-02-31T10:00:00Z'},
    ]) {
      await expectLater(
        repository(MockClient((_) async => response([row]))).fetchProducts(),
        throwsA(isA<CatalogApiException>()),
      );
    }
    await expectLater(
      repository(MockClient((_) async => response({'wrong': 'shape'})))
          .fetchProducts(),
      throwsA(isA<CatalogApiException>()),
    );
    expect(
      await repository(MockClient((_) async => response([]))).fetchProducts(),
      isEmpty,
    );
  });
  test('HTTP failure never substitutes a demo menu', () async {
    await expectLater(
      repository(MockClient((_) async => response({}, status: 503)))
          .fetchProducts(),
      throwsA(isA<CatalogApiException>()),
    );
  });
  test('captured read-only DB/API projection reaches Flutter without replacing business values', () async {
    final payload = jsonDecode(
      await File(
        'docs/testing/evidence/express-traceability-fixes-20261103/compiled-public-catalogue.json',
      ).readAsString(),
    );
    final rows = payload is List ? payload : payload['data'] as List;
    final decoded = await repository(MockClient((_) async => response(rows)))
        .fetchProducts();
    expect(decoded.length, rows.length);
    for (final p in decoded) {
      final row = rows.singleWhere((r) => r['id'] == p.id);
      expect(p.name, row['name']);
      expect(p.basePrice, row['basePriceMinor']);
      expect(p.available, row['available']);
      expect(p.kitchenId, row['kitchenId']);
      expect(p.provenance.stockStatus, row['metadata']?['stockStatus']);
      expect(p.provenance.allergensStatus, row['metadata']?['allergensStatus']);
    }
  });
  test(
    'failed catalog refresh keeps explicit stale data and disables ordering',
    () async {
      var fail = false;
      final c = CatalogController(
        repository(
          MockClient(
            (r) async => response(
              r.url.path.endsWith('categories')
                  ? [
                      {'id': 'cat', 'name': 'Cat', 'slug': 'cat'},
                    ]
                  : [productJson()],
              status: fail ? 503 : 200,
            ),
          ),
        ),
      );
      await c.load();
      expect(c.canOrder, isTrue);
      expect(c.lastSuccessfulRead, isNotNull);
      fail = true;
      await c.load();
      expect(c.products, hasLength(1));
      expect(c.stale, isTrue);
      expect(c.canOrder, isFalse);
      c.dispose();
    },
  );
  test('kitchen query and generation prevent an old zone response overwriting the new offer', () async {
    final old = Completer<http.Response>();
    final queries = <String?>[];
    final c = CatalogController(
      repository(
        MockClient((r) async {
          if (r.url.path.endsWith('categories')) {
            return response([
              {'id': 'cat', 'name': 'Cat'},
            ]);
          }
          queries.add(r.url.queryParameters['kitchenId']);
          if (r.url.queryParameters['kitchenId'] == 'old') return old.future;
          return response([
            {...productJson(), 'id': 'new', 'kitchenId': 'new'},
          ]);
        }),
      ),
    );
    c.setKitchen('old');
    await Future<void>.delayed(Duration.zero);
    c.setKitchen('new');
    await Future<void>.delayed(const Duration(milliseconds: 10));
    old.complete(response([productJson()]));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.products.single.id, 'new');
    expect(queries, ['old', 'new']);
    await c.search('plat');
    expect(queries.last, 'new');
    expect(c.suggestions, ['Plat synthétique']);
    c.dispose();
  });
  test('successful empty zone response invalidates service but retains stored addresses', () async {
    var empty = false;
    final a = api(
      MockClient(
        (_) async => response(
          empty
              ? []
              : [
                  {
                    'id': 'z',
                    'name': 'Zone',
                    'city': 'Ville',
                    'served': true,
                    'deliveryFee': 500,
                    'etaMinutes': 20,
                    'kitchenId': 'k',
                  },
                ],
        ),
      ),
    );
    final c = SessionController(
      auth: HttpAuthRepository(a),
      delivery: HttpDeliveryRepository(a),
    );
    await c.loadZones();
    expect(c.zone.kitchenId, 'k');
    final address = Address(
      id: 'address',
      userId: 'synthetic',
      label: 'Maison',
      line1: 'Fixture',
      district: 'Centre',
      city: 'Ville',
      zoneId: 'z',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    c.addresses = [address];
    c.selectedAddress = address;
    empty = true;
    await c.loadZones();
    expect(c.allZones, isEmpty);
    expect(c.zone.served, isFalse);
    expect(c.selectedAddress, isNull);
    expect(c.addresses.single.id, 'address');
    expect(c.zonesLastSuccessfulRead, isNotNull);
    c.dispose();
  });
  test('changing kitchen preserves incompatible cart lines and invalidates payment', () async {
    final c = CartController(
      cart: MockCartRepository(),
      pricing: MockPricingRepository(),
    );
    await c.init();
    await c.addItem(
      CartItem.fromBuilder(
        id: 'line',
        product: await product(),
        variant: null,
        modifiers: [],
        quantity: 1,
      ),
    );
    final count = c.items.length;
    c.setDeliveryContext('other', available: true);
    expect(c.items.length, count);
    expect(c.hasIncompatibleItems, isTrue);
    expect(c.readyToPay, isFalse);
    expect(
      c.quote.subtotal,
      c.items.fold<int>(0, (sum, item) => sum + item.lineTotal),
    );
    c.dispose();
  });
  test('invalid zones are errors; failed refresh preserves the previously selected zone', () async {
    dynamic body = [
      {
        'id': 'z',
        'name': 'Zone',
        'city': 'Ville',
        'kitchenId': 'k',
        'served': true,
        'deliveryFee': 500,
        'etaMinutes': 20,
      },
    ];
    final a = api(MockClient((_) async => response(body)));
    final session = SessionController(
      auth: HttpAuthRepository(a),
      delivery: HttpDeliveryRepository(a),
    );
    await session.loadZones();
    final stamp = session.zonesLastSuccessfulRead;
    for (final invalid in [
      {},
      [
        {
          'id': 'z',
          'name': 'Zone',
          'city': 'Ville',
          'kitchenId': 'k',
          'served': true,
          'deliveryFee': 1.5,
        },
      ],
    ]) {
      body = invalid;
      await session.loadZones();
      expect(session.zonesError, isNotNull);
      expect(session.zone.id, 'z');
      expect(session.zonesLastSuccessfulRead, stamp);
    }
    final catalog = CatalogController(MockCatalogRepository())
      ..products = [await product()]
      ..state = LoadState.ready;
    catalog.setContextVerified(false);
    expect(catalog.products, hasLength(1));
    expect(catalog.canOrder, isFalse);
    catalog.dispose();
    session.dispose();
  });
  test('quotes preserve server totals and structured preferences; invalid amounts fail explicitly', () async {
    var row = <String, dynamic>{
      'id': 'q',
      'expiresAt': '2026-11-03T20:00:00Z',
      'subtotal': 2500,
      'deliveryFee': 500,
      'serviceFee': 0,
      'discount': 0,
      'total': 3000,
    };
    final item = FoodBuilderController(await product())
      ..setInstructions('Sauce séparée');
    final line = item.buildCartItem();
    final repo = HttpPricingRepository(
      api(
        MockClient((r) async {
          expect(
            (jsonDecode(r.body)['items'] as List)
                .single['preferences']['instructions'],
            'Sauce séparée',
          );
          return response(row);
        }),
      ),
    );
    Future<PriceQuote> quote() =>
        repo.quote(items: [line], zone: null, addressId: 'address');
    expect((await quote()).serverTotal, 3000);
    row = {...row, 'total': 2999};
    await expectLater(quote(), throwsA(isA<ApiException>()));
    row = {...row, 'total': 3000, 'subtotal': 2500.5};
    await expectLater(quote(), throwsA(isA<FormatException>()));
    item.dispose();
  });
  test('order preserves independent states, unknown values and authoritative total', () async {
    var row = orderJson();
    final repo = HttpOrderRepository(
      api(MockClient((_) async => response(row))),
    );
    final pending = (await repo.fetchOrder('order'))!;
    expect(pending.orderStatus, OrderStatus.created);
    expect(pending.timelineIndex, -1);
    expect(pending.total, 1500);
    row = {...orderJson(), 'status': 'CONFIRMED', 'deliveryStatus': 'ASSIGNED'};
    expect((await repo.fetchOrder('order'))!.timelineIndex, -1);
    row = {
      ...orderJson(),
      'status': 'CONFIRMED',
      'paymentStatus': 'PARTIALLY_REFUNDED',
      'deliveryStatus': 'OFFERED',
    };
    final offered = (await repo.fetchOrder('order'))!;
    expect(offered.deliveryStatus, DeliveryStatus.offered);
    expect(offered.timelineIndex, 0);
    expect(offered.paymentStatus, PaymentStatus.partiallyRefunded);
    row = {...row, 'paymentStatus': 'REFUNDED'};
    expect(
      (await repo.fetchOrder('order'))!.paymentStatus,
      PaymentStatus.refunded,
    );
    row = {...row, 'deliveryStatus': 'ASSIGNED'};
    expect((await repo.fetchOrder('order'))!.timelineIndex, 2);
    row = {...row, 'deliveryStatus': 'PICKED_UP'};
    expect((await repo.fetchOrder('order'))!.timelineIndex, 3);
    row = {...row, 'deliveryStatus': 'FUTURE_STATE'};
    final unknown = (await repo.fetchOrder('order'))!;
    expect(unknown.deliveryStatus, DeliveryStatus.unknown);
    expect(unknown.rawDeliveryStatus, 'FUTURE_STATE');
    row = {...row, 'total': 999};
    await expectLater(repo.fetchOrder('order'), throwsA(isA<ApiException>()));
  });
  test(
    'failed order refresh reports staleness without advancing the stored state',
    () async {
      var fail = false;
      final c = OrderController(
        HttpOrderRepository(
          api(
            MockClient(
              (_) async => response(orderJson(), status: fail ? 503 : 200),
            ),
          ),
        ),
      );
      await c.refreshOrder('order');
      fail = true;
      await expectLater(c.refreshOrder('order'), throwsA(isA<ApiException>()));
      expect(c.stale('order'), isTrue);
      expect(c.byId('order')!.timelineIndex, -1);
      expect(c.lastSuccessfulRead['order'], isNotNull);
      c.dispose();
    },
  );
  test('failed order list refresh retains readable orders and last successful time', () async {
    var fail = false;
    final c = OrderController(
      HttpOrderRepository(
        api(
          MockClient(
            (_) async => response({
              'items': [orderJson()],
              'nextCursor': null,
            }, status: fail ? 503 : 200),
          ),
        ),
      ),
    );
    await c.load();
    final time = c.listLastSuccessfulRead;
    fail = true;
    await c.load();
    expect(c.orders.single.id, 'order');
    expect(c.listStale, isTrue);
    expect(c.listLastSuccessfulRead, time);
    c.dispose();
  });
  test(
    'cart centrally refuses additions when catalog freshness is unverified',
    () async {
      final c = CartController(
        cart: MockCartRepository(),
        pricing: MockPricingRepository(),
      );
      await c.init();
      c.setAdditionsAllowed(false);
      await expectLater(
        c.addItem(
          CartItem.fromBuilder(
            id: 'blocked',
            product: await product(),
            variant: null,
            modifiers: [],
            quantity: 1,
          ),
        ),
        throwsA(isA<ApiException>()),
      );
      expect(c.items, isEmpty);
      c.dispose();
    },
  );
  test('structured preferences restore without duplication; catalog piment replaces generic piment', () async {
    final p = await product();
    final b = FoodBuilderController(p);
    b.setSpiceLevel('Épicé');
    b.togglePreference('Sans oignon');
    b.setInstructions('Sauce à part');
    final restored = FoodBuilderController(p, initialItem: b.buildCartItem());
    expect(restored.spiceLevel, 'Épicé');
    restored.setSpiceLevel('Sans piment');
    expect(
      restored.composedNote,
      'Piment : Sans piment · Sans oignon · Sauce à part',
    );
    final legacy = FoodBuilderController(
      p,
      initialItem: CartItem.fromBuilder(
        id: 'old',
        product: p,
        variant: null,
        modifiers: [],
        quantity: 1,
        note: 'Piment : Épicé',
      ),
    );
    expect(legacy.legacyNote, isTrue);
    legacy.setSpiceLevel('Sans piment');
    expect(legacy.composedNote, 'Piment : Épicé');
    final scoped = Product.fromJson({
      ...p.toJson(),
      'modifierGroups': [
        const ModifierGroup(
          id: 'piment',
          title: 'Piment',
          selection: ModifierSelection.single,
          min: 0,
          max: 1,
          step: 1,
          options: [],
        ).toJson(),
      ],
    });
    final group = FoodBuilderController(scoped);
    expect(group.genericSpiceAllowed, isFalse);
    b.dispose();
    restored.dispose();
    legacy.dispose();
    group.dispose();
  });
  test('coupon conditions survive decoding and a candidate is not a validated discount', () async {
    final a = api(
      MockClient(
        (_) async => response({
          'items': [
            {
              'code': 'OLD',
              'discount': 500,
              'freeDelivery': false,
              'startsAt': '2020-01-01T00:00:00Z',
              'expiresAt': '2021-01-01T00:00:00Z',
              'active': true,
              'minimumTotal': 3000,
              'usedCount': 1,
              'maxUses': 2,
            },
          ],
        }),
      ),
    );
    final coupon = (await HttpEngagementRepository(a).fetchCoupons()).single;
    expect(coupon.unavailable, isTrue);
    expect(coupon.minimumTotal, 3000);
    final candidate = await HttpPricingRepository(a).validateCoupon('maybe');
    expect(candidate!.discount, 0);
  });
  test('coupon becomes validated only after a successful server quote and loses that status on failure', () async {
    var fail = false;
    var requests = 0;
    final pricing = HttpPricingRepository(
      api(
        MockClient((r) async {
          requests++;
          expect(jsonDecode(r.body)['couponCode'], 'SYNTHETIC');
          return response({
            'id': 'q',
            'expiresAt': '2099-01-01T00:00:00Z',
            'subtotal': 2500,
            'deliveryFee': 500,
            'serviceFee': 0,
            'discount': 500,
            'total': 2500,
          }, status: fail ? 503 : 200);
        }),
      ),
    );
    final c = CartController(cart: MockCartRepository(), pricing: pricing);
    await c.init();
    await c.addItem(
      CartItem.fromBuilder(
        id: 'line',
        product: await product(),
        variant: null,
        modifiers: [],
        quantity: 1,
      ),
    );
    await c.applyCoupon('synthetic');
    expect(c.couponValidated, isFalse);
    expect(requests, 0);
    final now = DateTime.utc(2026);
    await c.setAddress(
      Address(
        id: 'address',
        userId: 'synthetic',
        label: 'Maison',
        line1: 'Fixture',
        district: 'Centre',
        city: 'Ville',
        zoneId: 'z',
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect(c.couponValidated, isTrue);
    expect(c.quote.discount, 500);
    fail = true;
    await c.refreshQuote();
    expect(c.couponValidated, isFalse);
    expect(c.quoteError, isNotNull);
    c.dispose();
  });
  for (final width in [390.0, 1280.0]) {
    testWidgets(
      'loading, error, empty, TEST cards, quick add and cart fit at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final p = await product();
        final c = CatalogController(MockCatalogRepository());
        final cart = CartController(
          cart: MockCartRepository(),
          pricing: MockPricingRepository(),
        );
        await tester.runAsync(() => cart.init());
        await tester.runAsync(
          () => cart.addItem(
            CartItem.fromBuilder(
              id: 'line',
              product: p,
              variant: null,
              modifiers: [],
              quantity: 1,
            ),
          ),
        );
        final session = SessionController(
          auth: MockAuthRepository(),
          delivery: MockDeliveryRepository(),
        );
        final boundary = GlobalKey();
        Future<void> show(
          Widget page,
          String name, {
          bool loading = false,
        }) async {
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider.value(value: c),
                ChangeNotifierProvider.value(value: cart),
                ChangeNotifierProvider.value(value: session),
              ],
              child: RepaintBoundary(
                key: boundary,
                child: MaterialApp(
                  theme: lightTheme,
                  home: KeyedSubtree(key: ValueKey(name), child: page),
                ),
              ),
            ),
          );
          if (loading) {
            await tester.pump(const Duration(milliseconds: 150));
          } else {
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
          await tester.runAsync(() async {
            final img =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            final capture = File(
              'docs/testing/evidence/express-traceability-fixes-20261103/$name-${width.toInt()}.png',
            );
            await capture.parent.create(recursive: true);
            await capture.writeAsBytes(data!.buffer.asUint8List());
            img.dispose();
          });
        }

        c.state = LoadState.loading;
        await show(
          const ProductDetailPage(productId: 'product'),
          'loading',
          loading: true,
        );
        c.state = LoadState.error;
        c.error = 'offline';
        await show(const ProductDetailPage(productId: 'product'), 'error');
        expect(find.text('Catalogue indisponible'), findsOneWidget);
        c.state = LoadState.ready;
        c.error = null;
        await show(const ProductDetailPage(productId: 'product'), 'missing');
        expect(find.text('Plat introuvable'), findsWidgets);
        await show(const HomePage(), 'home-empty');
        expect(find.text('Aucune offre pour cette zone'), findsOneWidget);
        c.products = [p];
        await show(const CatalogPage(), 'catalog');
        expect(find.textContaining('Stock TEST'), findsWidgets);
        await show(
          Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  ProductListCard(product: p, onTap: () {}, onAdd: () {}),
                  SizedBox(
                    width: 220,
                    child: ProductTile(product: p, onTap: () {}, onAdd: () {}),
                  ),
                ],
              ),
            ),
          ),
          'cards',
        );
        await show(Scaffold(body: QuickAddSheet(product: p)), 'quick-add');
        expect(find.textContaining('llergène'), findsNothing);
        expect(
          tester
              .widget<ElevatedButton>(
                find.widgetWithText(ElevatedButton, 'Ajouter au panier'),
              )
              .onPressed,
          isNotNull,
        );
        cart.setDeliveryContext('different', available: true);
        await show(const CartPage(), 'cart');
        expect(
          find.textContaining('revalidés pour cette zone'),
          findsOneWidget,
        );
        cart.coupon = const Coupon(code: 'SYNTHETIC', label: 'Fixture');
        cart.notifyListeners();
        await tester.pumpAndSettle();
        expect(find.textContaining('Code saisi'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        c.dispose();
        cart.dispose();
        session.dispose();
      },
    );
    testWidgets(
      'provenance and stale controls render without overflow at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final p = await product();
        final c = CatalogController(MockCatalogRepository())
          ..products = [p]
          ..state = LoadState.error
          ..lastSuccessfulRead = DateTime(2026, 11, 3, 10)
          ..error = 'offline';
        final boundary = GlobalKey();
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: c,
            child: RepaintBoundary(
              key: boundary,
              child: MaterialApp(
                theme: lightTheme,
                home: ProductDetailPage(productId: p.id),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(CatalogFreshnessNotice), findsOneWidget);
        final button = find.widgetWithText(
          ElevatedButton,
          'Ajouter · 2 500 FCFA',
        );
        expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final f = File(
            'docs/testing/evidence/express-traceability-fixes-20261103/detail-${width.toInt()}.png',
          );
          await f.parent.create(recursive: true);
          await f.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox.shrink());
        c.dispose();
      },
    );
  }
}
