import 'package:miadounou/core/repositories/reputation_repository.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';

import 'core/state/order_realtime.dart';

import 'package:miadounou/core/config/app_locale.dart';

import 'core/repositories/secure_session_storage.dart';
import 'core/repositories/session_storage.dart';
import 'core/state/session_bootstrap.dart';
import 'core/maps/maps_repository.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/config/app_environment.dart';
import 'core/repositories/http_api_client.dart';
import 'core/repositories/http_repositories.dart';
import 'core/repositories/checkout_recovery.dart';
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
class MiadounouApp extends StatefulWidget {
  const MiadounouApp({super.key, required this.notificationService});

  final NotificationService notificationService;

  @override
  State<MiadounouApp> createState() => _MiadounouAppState();
}

class _MiadounouAppState extends State<MiadounouApp> {
  late final Widget _application = _createApplication();

  @override
  Widget build(BuildContext context) => _application;

  Widget _createApplication() {
    final api = HttpApiClient(
      baseUrl: AppEnvironment.apiBaseUrl,
      sessionStore: AppEnvironment.useDemoData
          ? null
          : mobileSessionStore(AppEnvironment.apiBaseUrl),
    );
    final checkoutStore = CheckoutRecoveryStore();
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
        : HttpOrderRepository(api, checkoutStore: checkoutStore);
    final AuthRepository authRepo = AppEnvironment.useDemoData
        ? MockAuthRepository()
        : HttpAuthRepository(
            api,
            onLogout: (owner) => owner == null
                ? Future<void>.value()
                : checkoutStore.clearOwner(api.environmentKey, owner),
          );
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
        if (!AppEnvironment.useDemoData) Provider<ReputationRepository>.value(value: HttpReputationRepository(api)),
        if (!AppEnvironment.useDemoData)
          Provider<CakeQuotesRepository>.value(
            value: HttpCakeQuotesRepository(
              api,
              createOrder:
                  (orderRepo as HttpOrderRepository).createFromServerQuote,
            ),
          ),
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
        Provider<NotificationService>.value(value: widget.notificationService),
        ChangeNotifierProvider(
          create: (_) => OrderController(
            orderRepo,
            realtimeFactory: AppEnvironment.useDemoData
                ? null
                : (id, invalidate, current) => OrderRealtime(
                    endpoint: Uri.parse(AppEnvironment.apiBaseUrl),
                    orderId: id,
                    token: () => current() ? api.accessToken : null,
                    onInvalidate: invalidate,
                  ),
          ),
        ),
        ChangeNotifierProvider(create: (_) => SupportController(supportRepo)),
        ChangeNotifierProvider(
          create: (_) => EngagementController(engagementRepo),
        ),
        ChangeNotifierProvider(
          create: (context) {
            final session = SessionController(
              auth: authRepo,
              localPreferences: SessionPreferencesStore(
                "${AppEnvironment.useDemoData ? 'demo:' : ''}${api.environmentKey}",
              ),
              onAccountChanged: () {
                context.read<CartController>().resetAccount();
                context.read<CatalogController>().resetAccount();
                context.read<OrderController>().resetAccount();
                context.read<SupportController>().resetAccount();
                context.read<EngagementController>().resetAccount();
              },
              onAccountReady: () => context.read<CartController>().init(),
              onSignedOut: () => AppRouter.router.go(AppRoutes.login),
              delivery: deliveryRepo,
              notificationTokens: notificationTokens,
              notificationPermissions: AppEnvironment.useDemoData
                  ? null
                  : const NotificationPermissionService(),
            );
            api.onSessionExpired = () {
              if (session.initialized &&
                  session.isCurrentAccount(session.accountEpoch)) {
                session.resetAccount();
                AppRouter.router.go(AppRoutes.login);
              }
            };
            session.loadZones();
            return session;
          },
        ),
      ],
      child: SessionBootstrap(
        child: MaterialApp.router(
          locale: AppLocale.locale,
          supportedLocales: AppLocale.supportedLocales,
          localizationsDelegates: AppLocale.delegates,
          title: 'MIADOUNOU EXPRESS',
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: lightTheme,
          themeMode: ThemeMode.light,
          routerConfig: AppRouter.router,
        ),
      ),
    );
  }
}
