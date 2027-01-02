import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/meals_repository.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/repositories/subscriptions_repository.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';
import 'package:provider/provider.dart';

import '../catalog_builder_fixes_test.dart' show ImmediatePrices;
import 'group_server.dart';
import 'meal_server.dart';
import 'mock_repositories.dart';
import 'subscription_server.dart';

Product dish(
  String id, {
  String name = 'Garba royal',
  String kitchen = 'k1',
  bool cake = false,
  List<ModifierGroup> choices = const [],
}) => Product(
  id: id,
  kitchenId: kitchen,
  offerId: 'offer-$id',
  name: name,
  shortDescription: '',
  description: '',
  categoryId: 'category',
  basePrice: 3500,
  imageAsset: '',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  cakePolicy: cake ? const CakePolicy(minimumLeadHours: 36) : null,
  configurable: choices.isNotEmpty,
  modifierGroups: choices,
);

CartItem cartLine(Product product, {int quantity = 1}) => CartItem.fromBuilder(
  id: 'line-${product.id}',
  product: product,
  variant: null,
  modifiers: const [],
  quantity: quantity,
);

/// L'application vue par une personne connectée : vrai routeur, faux serveur.
class GroupBench {
  GroupBench({Map<String, dynamic>? view}) : server = GroupServer(view) {
    server.answer = _route;
  }
  final GroupServer server;
  final session = SessionController(
    auth: MockAuthRepository(),
    delivery: _BenchDelivery(),
  );
  final personal = ImmediateCart();
  PricingRepository pricing = ImmediatePrices();
  OrderRepository orders = MockOrderRepository();
  List<Product> products = [dish('meal')];
  late CartController cart;
  late GoRouter router;
  bool enabled = true;
  List<Map<String, dynamic>> groups = [];
  Map<String, dynamic> preview = {
    'name': 'Midi bureau',
    'ownerName': 'Koffi',
    'kitchenName': 'Cuisine Cocody',
    'area': 'Cocody',
    'deadlineLabel': 'Aujourd’hui 11:30',
    'slotLabel': null,
    'alreadyMember': false,
  };

  final meals = MealRoutes();
  final subscriptions = SubscriptionRoutes();
  List<Map<String, dynamic>> compositions = [];

  http.Response _route(http.Request r) {
    if (r.url.path.startsWith('/api/v1/schedules')) return meals(r);
    if (r.url.path.startsWith('/api/v1/subscriptions')) {
      return subscriptions(r);
    }
    if (r.url.path.endsWith('/me/compositions')) {
      return reply({'items': compositions});
    }
    final path = r.url.path.replaceFirst('/api/v1/group-orders', '');
    if (path.isEmpty && r.method == 'GET') {
      return reply({'enabled': enabled, 'nextCursor': null, 'items': groups});
    }
    if (path == '/preview') return reply(preview);
    if (path.endsWith('/leave')) return reply({'left': true});
    return reply(server.view);
  }

  String get location {
    final shown = router.routerDelegate.currentConfiguration;
    final last = shown.last;
    return '${last is ImperativeRouteMatch ? last.matches.uri : shown.uri}';
  }

  Map<String, dynamic> body(int i) =>
      jsonDecode(server.writes[i].body) as Map<String, dynamic>;

  Future<void> open(
    WidgetTester tester,
    String location, {
    Size size = const Size(390, 2400),
    double scale = 1,
    bool signedIn = true,
    List<CartItem> items = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    session
      ..isAuthenticated = signedIn
      ..user = signedIn ? await MockAuthRepository().fetchCurrentUser() : null
      ..onboardingDone = true;
    if (signedIn) {
      session
        ..addresses = [_address]
        ..selectedAddress = _address;
    }
    await session.loadZones();
    if (signedIn) session.selectedAddress = _address;
    server.api.accessToken = signedIn ? 'token' : null;
    await personal.save(items);
    cart = CartController(cart: personal, pricing: pricing);
    await cart.init();
    router = AppRouter.createRouter(
      session: session,
      initialLocation: location,
    );
    await tester.pumpWidget(
      MultiProvider(
        key: UniqueKey(),
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider(create: (_) => cart),
          Provider<CatalogRepository>(create: (_) => FixedCatalog(products)),
          ChangeNotifierProvider(
            create: (_) => CatalogController(FixedCatalog(products))
              ..products = products
              ..kitchenId = 'k1'
              ..state = LoadState.ready,
          ),
          Provider<PricingRepository>.value(value: pricing),
          Provider<OrderRepository>.value(value: orders),
          Provider<AuthRepository>(create: (_) => MockAuthRepository()),
          ChangeNotifierProvider(create: (_) => OrderController(orders)),
          ChangeNotifierProvider(
            create: (_) => EngagementController(MockEngagementRepository()),
          ),
          Provider.value(value: server.repository),
          Provider(create: (_) => CompositionsRepository(server.api)),
          ChangeNotifierProvider(
            create: (_) => GroupListController(server.repository),
          ),
          ChangeNotifierProvider(
            create: (_) => MealWeekController(MealsRepository(server.api)),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                SubscriptionController(SubscriptionsRepository(server.api)),
          ),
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

/// L'adresse de la personne connectée.
Address benchAddress({int plannedMeals = 0}) => Address(
  id: 'a1',
  userId: 'u1',
  label: 'Bureau',
  line1: 'Rue des Jardins',
  district: 'Cocody',
  city: 'Abidjan',
  zoneId: 'z1',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
  plannedMeals: plannedMeals,
);
final _address = benchAddress();

class _BenchDelivery extends MockDeliveryRepository {
  @override
  Future<List<DeliveryZone>> fetchZones() async => const [
    DeliveryZone(
      id: 'z1',
      name: 'Cocody',
      city: 'Abidjan',
      kitchenId: 'k1',
      served: true,
      deliveryFee: 1000,
      etaMinutes: 35,
    ),
  ];
}

class ImmediateCart extends MockCartRepository {
  int saves = 0;
  List<CartItem> items = const [];
  @override
  Future<List<CartItem>> load() async => items;
  @override
  Future<void> save(List<CartItem> items) async {
    saves++;
    this.items = items;
  }
}

/// Le menu d'une cuisine, lu comme le fait le groupe.
class FixedCatalog extends MockCatalogRepository {
  FixedCatalog(this.all);
  final List<Product> all;
  @override
  Future<List<Category>> fetchCategories() async => [
    const Category(
      id: 'category',
      name: 'Plats',
      slug: 'plats',
      imageAsset: '',
      tagline: '',
    ),
  ];
  @override
  Future<List<Product>> fetchProducts({
    String? categoryId,
    String? query,
    String? kitchenId,
  }) async => [
    for (final p in all)
      if (kitchenId == null || p.kitchenId == kitchenId) p,
  ];
  @override
  Future<Product> fetchProduct(String id) async =>
      all.firstWhere((p) => p.id == id);
}

Future<void> tapOn(WidgetTester tester, Object what) async {
  final finder = what is Finder ? what : find.text(what as String);
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}
