import 'core/maps/maps_repository.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/config/app_environment.dart';
import 'core/repositories/http_api_client.dart';
import 'core/repositories/http_repositories.dart';
import 'core/repositories/mock_repositories.dart';
import 'core/repositories/repositories.dart';
import 'core/state/cart_controller.dart';
import 'core/state/catalog_controller.dart';
import 'core/state/engagement_controller.dart';
import 'core/state/order_controller.dart';
import 'core/state/session_controller.dart';
import 'core/state/support_controller.dart';
import 'core/notifications/notification_permission_service.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/notification_token_service.dart';
import 'nav.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifications = NotificationService();
  await notifications.initialize();
  runApp(MiadounouApp(notificationService: notifications));
  WidgetsBinding.instance.addPostFrameCallback((_) {
    notifications.attachRouter(AppRouter.router);
  });
}

/// MIADOUNOU EXPRESS — dark kitchen & customisable meal delivery.
class MiadounouApp extends StatelessWidget {
  const MiadounouApp({super.key, required this.notificationService});

  final NotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    final api = HttpApiClient(baseUrl: AppEnvironment.apiBaseUrl);
    final notificationTokens =
        AppEnvironment.useDemoData ? null : NotificationTokenService(api);
    final CatalogRepository catalogRepo = AppEnvironment.useDemoData
        ? MockCatalogRepository()
        : HttpCatalogRepository(baseUrl: AppEnvironment.apiBaseUrl);
    final PricingRepository pricingRepo = AppEnvironment.useDemoData
        ? MockPricingRepository()
        : HttpPricingRepository(api);
    final CartRepository cartRepo = AppEnvironment.useDemoData
        ? MockCartRepository()
        : HttpCartRepository(api);
    final OrderRepository orderRepo = AppEnvironment.useDemoData
        ? MockOrderRepository()
        : HttpOrderRepository(api);
    final AuthRepository authRepo = AppEnvironment.useDemoData
        ? MockAuthRepository()
        : HttpAuthRepository(api);
    final DeliveryRepository deliveryRepo = AppEnvironment.useDemoData
        ? MockDeliveryRepository()
        : HttpDeliveryRepository(api);
    final SupportRepository supportRepo = AppEnvironment.useDemoData
        ? MockSupportRepository()
        : HttpSupportRepository(api);
    final EngagementRepository engagementRepo = AppEnvironment.useDemoData
        ? MockEngagementRepository()
        : HttpEngagementRepository(api);
    final FavoritesRepository favoritesRepo =
        engagementRepo as FavoritesRepository;

    return MultiProvider(
      providers: [
        Provider<MapsRepository>.value(
            value: AppEnvironment.useDemoData
                ? UnavailableMapsRepository()
                : HttpMapsRepository(api)),
        Provider<CatalogRepository>.value(value: catalogRepo),
        Provider<PricingRepository>.value(value: pricingRepo),
        Provider<CartRepository>.value(value: cartRepo),
        Provider<OrderRepository>.value(value: orderRepo),
        Provider<AuthRepository>.value(value: authRepo),
        Provider<DeliveryRepository>.value(value: deliveryRepo),
        Provider<SupportRepository>.value(value: supportRepo),
        Provider<EngagementRepository>.value(value: engagementRepo),
        Provider<FavoritesRepository>.value(value: favoritesRepo),
        ChangeNotifierProvider(
            create: (_) =>
                CatalogController(catalogRepo, favorites: favoritesRepo)
                  ..load()),
        ChangeNotifierProvider(
            create: (_) =>
                CartController(cart: cartRepo, pricing: pricingRepo)..init()),
        ChangeNotifierProvider(
          create: (_) => SessionController(
              auth: authRepo,
              delivery: deliveryRepo,
              notificationTokens: notificationTokens,
              notificationPermissions: AppEnvironment.useDemoData
                  ? null
                  : const NotificationPermissionService())
            ..loadZones(),
        ),
        Provider<NotificationService>.value(value: notificationService),
        ChangeNotifierProvider(create: (_) => OrderController(orderRepo)),
        ChangeNotifierProvider(create: (_) => SupportController(supportRepo)),
        ChangeNotifierProvider(
            create: (_) => EngagementController(engagementRepo)),
      ],
      child: MaterialApp.router(
        title: 'MIADOUNOU EXPRESS',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: lightTheme,
        themeMode: ThemeMode.light,
        routerConfig: AppRouter.router,
      ),
    );
  }
}
