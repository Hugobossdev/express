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
import 'core/notifications/notification_listener.dart' as push;
import 'core/notifications/notification_service.dart';
import 'core/notifications/notification_token_service.dart';
import 'nav.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AppEnvironment.useDemoData && !AppEnvironment.apiConfigured) {
    runApp(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Configuration de connexion manquante. '
                'Renseigne API_BASE_URL dans .env et relance l’application '
                'avec --dart-define-from-file=.env.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  final notifications = NotificationService();
  await notifications.initialize();
  runApp(MiadounouApp(notificationService: notifications));
}

/// MIADOUNOU EXPRESS — dark kitchen & customisable meal delivery.
class MiadounouApp extends StatelessWidget {
  const MiadounouApp({super.key, required this.notificationService});

  final NotificationService notificationService;

  @override
  Widget build(BuildContext context) {
    final api = HttpApiClient(baseUrl: AppEnvironment.apiBaseUrl);
    final notificationTokens = AppEnvironment.useDemoData
        ? null
        : NotificationTokenService(api);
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
        Provider<HttpApiClient>.value(value: api),
        Provider<MapsRepository>.value(
          value: AppEnvironment.useDemoData
              ? UnavailableMapsRepository()
              : HttpMapsRepository(api),
        ),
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
              CatalogController(catalogRepo, favorites: favoritesRepo)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              CartController(cart: cartRepo, pricing: pricingRepo)..init(),
        ),
        ChangeNotifierProvider(
          create: (_) {
            final session = SessionController(
              auth: authRepo,
              delivery: deliveryRepo,
              notificationTokens: notificationTokens,
              notificationPermissions: AppEnvironment.useDemoData
                  ? null
                  : const NotificationPermissionService(),
            )..loadZones();
            api.onSessionExpired = () {
              session.expireSession();
              AppRouter.router.go(AppRoutes.login);
            };
            return session;
          },
        ),
        Provider<NotificationService>.value(value: notificationService),
        ChangeNotifierProvider(create: (_) => OrderController(orderRepo)),
        ChangeNotifierProvider(create: (_) => SupportController(supportRepo)),
        ChangeNotifierProvider(
          create: (_) => EngagementController(engagementRepo),
        ),
      ],
      child: MaterialApp.router(
        title: 'MIADOUNOU EXPRESS',
        builder: (context, child) => push.NotificationListener(
          service: notificationService,
          child: child ?? const SizedBox.shrink(),
        ),
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: lightTheme,
        themeMode: ThemeMode.light,
        routerConfig: AppRouter.router,
      ),
    );
  }
}
