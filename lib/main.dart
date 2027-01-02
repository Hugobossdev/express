import 'dart:async';

import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/session/session_persistence.dart';
import 'core/repositories/reviews_repository.dart';
import 'core/repositories/budget_repository.dart';
import 'core/repositories/compositions_repository.dart';
import 'core/state/builder_drafts.dart';
import 'core/repositories/groups_repository.dart';
import 'core/repositories/meals_repository.dart';
import 'core/repositories/subscriptions_repository.dart';
import 'core/maps/maps_repository.dart';
import 'core/models/cart_models.dart';

import 'package:go_router/go_router.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/config/app_environment.dart';
import 'core/repositories/http_api_client.dart';
import 'core/repositories/http_repositories.dart';
import 'core/repositories/repositories.dart';
import 'core/state/cart_controller.dart';
import 'core/state/catalog_controller.dart';
import 'core/state/engagement_controller.dart';
import 'core/state/group_list_controller.dart';
import 'core/state/meal_week_controller.dart';
import 'core/state/order_controller.dart';
import 'core/state/session_controller.dart';
import 'core/state/subscription_controller.dart';
import 'core/state/support_controller.dart';
import 'core/notifications/notification_permission_service.dart';
import 'core/notifications/notification_listener.dart' as push;
import 'core/notifications/notification_service.dart';
import 'core/notifications/notification_token_service.dart';
import 'nav.dart';
import 'theme.dart';
import 'shared/widgets/brand_widgets.dart';
import 'shared/widgets/network_banner.dart';
import 'core/state/recent_searches.dart';
import 'features/checkout/payment_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!AppEnvironment.apiConfigured) {
    runApp(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'L’application est temporairement indisponible. '
                'Veuillez réessayer plus tard.',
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
  final drafts = BuilderDrafts();
  await drafts.load();
  runApp(MiadounouApp(notificationService: notifications, drafts: drafts));
}

/// MIADOUNOU EXPRESS — dark kitchen & customisable meal delivery.
class MiadounouApp extends StatefulWidget {
  const MiadounouApp({
    super.key,
    required this.notificationService,
    required this.drafts,
  });

  final NotificationService notificationService;
  final BuilderDrafts drafts;

  @override
  State<MiadounouApp> createState() => _MiadounouAppState();
}

class _MiadounouAppState extends State<MiadounouApp> {
  late final HttpApiClient api;
  late final CartRepository cartRepo;
  late final CatalogRepository catalogRepo;
  late final PricingRepository pricingRepo;
  late final OrderRepository orderRepo;
  late final AuthRepository authRepo;
  late final DeliveryRepository deliveryRepo;
  late final SupportRepository supportRepo;
  late final EngagementRepository engagementRepo;
  late final FavoritesRepository favoritesRepo;
  late final SessionController session;
  late final GoRouter router;
  late final MapsRepository mapsRepo = HttpMapsRepository(api);
  late final groupsRepo = GroupsRepository(api);
  late final mealsRepo = MealsRepository(api);
  late final subscriptionsRepo = SubscriptionsRepository(api);
  Future<List<CartItem>> _guestForScope = Future.value(const []);
  @override
  void initState() {
    super.initState();
    api = HttpApiClient(baseUrl: AppEnvironment.apiBaseUrl);
    final notificationTokens = NotificationTokenService(api);
    catalogRepo = HttpCatalogRepository(baseUrl: AppEnvironment.apiBaseUrl);
    pricingRepo = HttpPricingRepository(api);
    cartRepo = HttpCartRepository(api);
    orderRepo = HttpOrderRepository(api);
    authRepo = HttpAuthRepository(api);
    deliveryRepo = HttpDeliveryRepository(api);
    supportRepo = HttpSupportRepository(api);
    engagementRepo = HttpEngagementRepository(api);
    favoritesRepo = engagementRepo as FavoritesRepository;

    session = SessionController(
      auth: authRepo,
      delivery: deliveryRepo,
      notificationTokens: notificationTokens,
      notificationPermissions: const NotificationPermissionService(),
      persistence: StoredSession(api),
    );
    session.onSessionChanged = (authenticated) {
      if (orderRepo is HttpOrderRepository) {
        (orderRepo as HttpOrderRepository).resetLocal(signedIn: authenticated);
      }
      if (authRepo is HttpAuthRepository) {
        (authRepo as HttpAuthRepository).clearPrivateCache();
      }
      _guestForScope = authenticated
          ? cartRepo.takeGuestItems()
          : Future.value(const []);
      if (!authenticated) {
        cartRepo.resetLocal();
        // Search terms and notes can be personal: gone with the sign-out.
        RecentSearches.clear();
        widget.drafts.clear();
        PaymentPreferences.clear();
      }
    };
    router = AppRouter.createRouter(session: session);
    AppRouter.router = router;
    api.onSessionExpired = session.expireSession;
    session.loadZones();
    session.startup = session.restore();
  }

  @override
  void dispose() {
    router.dispose();
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: session,
    // Seule la frontière d'identité reconstruit l'arbre privé.
    child: Selector<SessionController, int>(
      selector: (_, current) => current.revision,
      builder: (context, revision, _) => _SessionData(
        key: ValueKey(revision),
        app: this,
        guestItems: _guestForScope,
      ),
    ),
  );
}

/// The entire private UI and its controllers are discarded at identity boundaries.
/// HTTP generation checks additionally reject late writes/responses.
class _SessionData extends StatelessWidget {
  const _SessionData({super.key, required this.app, required this.guestItems});
  final _MiadounouAppState app;
  final Future<List<CartItem>> guestItems;
  @override
  Widget build(BuildContext context) {
    final api = app.api,
        catalogRepo = app.catalogRepo,
        pricingRepo = app.pricingRepo;
    final cartRepo = app.cartRepo,
        orderRepo = app.orderRepo,
        authRepo = app.authRepo;
    final deliveryRepo = app.deliveryRepo, supportRepo = app.supportRepo;
    final engagementRepo = app.engagementRepo,
        favoritesRepo = app.favoritesRepo;
    return MultiProvider(
      providers: [
        Provider<HttpApiClient>.value(value: api),
        Provider(create: (_) => ReviewsRepository(api)),
        Provider(create: (_) => CompositionsRepository(api)),
        Provider(create: (_) => BudgetRepository(api)),
        Provider.value(value: app.widget.drafts),
        Provider.value(value: app.groupsRepo),
        ChangeNotifierProvider(
          create: (_) => GroupListController(app.groupsRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => MealWeekController(app.mealsRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => SubscriptionController(app.subscriptionsRepo),
        ),
        Provider<MapsRepository>.value(value: app.mapsRepo),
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
              CatalogController(catalogRepo, favorites: favoritesRepo),
        ),
        ChangeNotifierProvider(
          create: (_) {
            final cart = CartController(cart: cartRepo, pricing: pricingRepo);
            guestItems.then((guest) => cart.init(guestItems: guest));
            return cart;
          },
        ),
        Provider<NotificationService>.value(
          value: app.widget.notificationService,
        ),
        ChangeNotifierProvider(create: (_) => OrderController(orderRepo)),
        ChangeNotifierProvider(create: (_) => SupportController(supportRepo)),
        ChangeNotifierProvider(
          create: (_) => EngagementController(engagementRepo),
        ),
      ],
      child: DeliveryContext(
        child: MaterialApp.router(
          title: 'MIADOUNOU EXPRESS',
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => push.NotificationListener(
            service: app.widget.notificationService,
            child: NetworkBannerHost(
              child: ReadableWidth(child: child ?? const SizedBox.shrink()),
            ),
          ),
          debugShowCheckedModeBanner: false,
          theme: lightTheme,
          darkTheme: lightTheme,
          themeMode: ThemeMode.light,
          routerConfig: app.router,
        ),
      ),
    );
  }
}

/// Rebind public data without discarding private cart lines or manufacturing a scope.
@visibleForTesting
class DeliveryContext extends StatefulWidget {
  const DeliveryContext({required this.child});
  final Widget child;
  @override
  State<DeliveryContext> createState() => DeliveryContextState();
}

class DeliveryContextState extends State<DeliveryContext>
    with WidgetsBindingObserver {
  SessionController? _session;
  CatalogController? _catalog;
  String? _loadedFor;
  void _syncCatalog() {
    if (mounted) {
      context.read<CartController>().setAdditionsAllowed(_catalog!.canOrder);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.read<SessionController>();
    if (identical(session, _session)) return;
    _session?.removeListener(_sync);
    _session = session;
    session.addListener(_sync);
    _catalog?.removeListener(_syncCatalog);
    _catalog = context.read<CatalogController>();
    _catalog!.addListener(_syncCatalog);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _sync();
        _syncCatalog();
      }
    });
  }

  /// Session restaurée ou OTP : charge une seule fois commandes, fidélité et notifications.
  void _loadAccountData(SessionController session) {
    final userId = session.isAuthenticated ? session.user?.id : null;
    if (userId == _loadedFor) return;
    _loadedFor = userId;
    if (userId == null) return;
    final engagement = context.read<EngagementController>();
    unawaited(context.read<OrderController>().load());
    unawaited(engagement.loadLoyalty());
    unawaited(engagement.loadNotifications());
  }

  void _sync() {
    if (!mounted) return;
    final session = _session!;
    _loadAccountData(session);
    if (session.zonesLoading && session.zonesLastSuccessfulRead == null) return;
    final available = session.zone.orderable;
    final verified = session.zonesError == null;
    final catalog = context.read<CatalogController>();
    catalog.setContextVerified(verified);
    catalog.setKitchen(session.zone.kitchenId, available: available);
    context.read<CartController>().setDeliveryContext(
      session.zone.kitchenId,
      available: available && verified,
      zoneId: session.zone.id,
    );
    // The cart never keeps an address the customer deleted or replaced.
    final cart = context.read<CartController>();
    if (cart.addressId != null &&
        cart.addressId != session.selectedAddress?.id) {
      unawaited(cart.setAddress(session.selectedAddress));
    }
    context.read<EngagementController>().setKitchen(session.zone.kitchenId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final catalog = context.read<CatalogController>();
    if (catalog.needsRefresh) unawaited(catalog.load());
    unawaited(_session!.loadZones());
  }

  @override
  void dispose() {
    _session?.removeListener(_sync);
    _catalog?.removeListener(_syncCatalog);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
