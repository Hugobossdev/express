import 'features/support/reviews_page.dart';

import 'package:flutter/material.dart';

import 'core/state/session_controller.dart';
import 'core/models/catalog_models.dart';

import 'package:go_router/go_router.dart';

import 'features/auth/otp_page.dart';
import 'features/builder/food_builder_page.dart';
import 'features/account/favorites_page.dart';
import 'features/account/rewards_page.dart';
import 'features/account/settings_pages.dart';
import 'features/address/addresses_page.dart';
import 'features/builder/cake_builder_page.dart';
import 'features/catalog/product_detail_page.dart';
import 'features/checkout/checkout_page.dart';
import 'features/checkout/payment_page.dart';
import 'features/orders/order_tracking_page.dart';
import 'features/orders/reorder_page.dart';
import 'features/support/support_pages.dart';
import 'features/auth/phone_login_page.dart';
import 'features/auth/profile_setup_page.dart';
import 'features/cart/cart_page.dart';
import 'features/account/account_page.dart';
import 'features/catalog/catalog_page.dart';
import 'features/catalog/categories_page.dart';
import 'features/catalog/search_page.dart';
import 'features/home/home_page.dart';
import 'features/orders/orders_page.dart';
import 'features/shell/app_shell.dart';
import 'features/startup/language_page.dart';
import 'features/startup/onboarding_page.dart';
import 'features/startup/splash_page.dart';
import 'features/startup/zone_page.dart';
import 'shared/widgets/app_back_button.dart';
import 'features/upcoming/feature_pages.dart';

/// Route path constants. Use these instead of hard-coding route strings.
class AppRoutes {
  static String configure(
    Product product, {
    String? variantId,
    String? cartItemId,
    int quantity = 1,
  }) {
    final query = {
      if (product.isCake) 'productId': product.id,
      if (variantId != null) 'variantId': variantId,
      if (cartItemId != null && !product.isCake) 'cartItemId': cartItemId,
      if (!product.isCake && quantity != 1) 'quantity': '$quantity',
    };
    return Uri(
      path: product.isCake ? cakeBuilder : '$builder/${product.id}',
      queryParameters: query.isEmpty ? null : query,
    ).toString();
  }

  // Access & discovery
  static const String splash = '/'; // EX-01
  static const String onboarding = '/onboarding'; // EX-02
  static const String language = '/langue'; // EX-03
  static const String zone = '/zone'; // EX-04
  static const String login = '/connexion'; // EX-05
  static const String signup = '/inscription'; // EX-06
  static const String otp = '/otp'; // EX-07

  // Shell tabs
  static const String home = '/accueil'; // EX-08
  static const String explore = '/explorer'; // EX-09
  static const String cart = '/panier'; // EX-17
  static const String orders = '/commandes'; // EX-28
  static const String account = '/compte'; // EX-35

  // Catalog
  static const String catalog = '/catalogue'; // EX-10
  static const String search = '/recherche'; // EX-11
  static const String product = '/produit'; // EX-12 / EX-13
  static const String builder = '/food-builder'; // EX-14

  // Address & checkout
  static const String addresses = '/adresses'; // EX-19
  static const String addressEdit = '/adresses/editer'; // EX-20
  static const String zoneUnavailable = '/zone-non-desservie'; // EX-21
  static const String checkout = '/checkout'; // EX-22
  static const String payment = '/paiement'; // EX-23

  /// Former payment path (until 9 November 2026), kept as a redirect for
  /// PayDunya return links and notifications already issued.
  static const String legacyPayment = '/paiement-demo';
  static const String orderConfirmed = '/commande-confirmee'; // EX-25

  // Orders & support
  static const String tracking = '/suivi'; // EX-26
  static const String orderDetail = '/commande'; // EX-29
  static const String helpCenter = '/aide'; // EX-31
  static const String claim = '/reclamation'; // EX-32
  static const String ticket = '/ticket'; // EX-33
  static const String notifications = '/notifications'; // EX-37
  static const String privacy = '/confidentialite'; // EX-38
  static const String profile = '/profil';
  static const String settings = '/parametres';

  // P2
  static const String cakeBuilder = '/cake-builder'; // EX-15
  static const String favorites = '/favoris'; // EX-16
  static const String coupons = '/coupons'; // EX-18
  static const String reorder = '/recommander'; // EX-30
  static const String rewards = '/recompenses'; // EX-34
  static const String dietPrefs = '/preferences-alimentaires'; // EX-36
  static const String reviews = '/avis'; // EX-39
  static const String groupOrder = '/commande-groupe'; // EX-40
  static const String scheduled = '/repas-programmes'; // EX-41
  static const String aiAssistant = '/assistant-ia'; // EX-43
  static const String referral = '/parrainage';

  // P3
  static const String subscriptions = '/abonnements'; // EX-42
  static const String voiceOrder = '/commande-vocale'; // EX-44
}

CustomTransitionPage<void> _fadePage(Widget child, GoRouterState state) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    );

class AppRouter {
  static GoRouter router = createRouter();

  static GoRouter createRouter({
    String initialLocation = AppRoutes.splash,
    SessionController? session,
  }) {
    // Every detail route is addressable by its path and query parameters.
    // Reflect push/pop in the URL so browser reload and history stay coherent.
    GoRouter.optionURLReflectsImperativeAPIs = true;
    return GoRouter(
      refreshListenable: session,
      redirect: (context, state) {
        if (session == null) return null;
        if (session.isAuthenticated && state.uri.path == AppRoutes.otp) {
          return session.needsProfile
              ? AppRoutes.signup
              : session.takeReturnLocation();
        }
        final private = [
          AppRoutes.orders,
          AppRoutes.addresses,
          AppRoutes.checkout,
          AppRoutes.payment,
          AppRoutes.legacyPayment,
          AppRoutes.orderConfirmed,
          AppRoutes.tracking,
          AppRoutes.orderDetail,
          AppRoutes.claim,
          AppRoutes.ticket,
          AppRoutes.notifications,
          AppRoutes.privacy,
          AppRoutes.profile,
          AppRoutes.favorites,
          AppRoutes.rewards,
          AppRoutes.coupons,
          AppRoutes.reorder,
          AppRoutes.cakeBuilder,
          AppRoutes.groupOrder,
          AppRoutes.scheduled,
          AppRoutes.subscriptions,
        ];
        final protected = private.any(
          (p) => state.uri.path == p || state.uri.path.startsWith('$p/'),
        );
        if (protected && !session.isAuthenticated) {
          session.returnLocation = state.uri.toString();
          return AppRoutes.login;
        }
        return null;
      },
      navigatorKey: GlobalKey<NavigatorState>(),
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          name: 'splash',
          builder: (c, s) => const SplashPage(),
        ),
        GoRoute(
          path: AppRoutes.onboarding,
          name: 'onboarding',
          builder: (c, s) => const OnboardingPage(),
        ),
        GoRoute(
          path: AppRoutes.language,
          name: 'language',
          builder: (c, s) => LanguagePage(
            fromSettings: s.uri.queryParameters['mode'] == 'preferences',
          ),
        ),
        GoRoute(
          path: AppRoutes.zone,
          name: 'zone',
          builder: (c, s) => const ZonePage(),
        ),
        GoRoute(
          path: AppRoutes.login,
          name: 'login',
          builder: (c, s) => const PhoneLoginPage(),
        ),
        GoRoute(
          path: AppRoutes.signup,
          name: 'signup',
          builder: (c, s) => const ProfileSetupPage(),
        ),
        GoRoute(
          path: AppRoutes.otp,
          name: 'otp',
          builder: (c, s) =>
              OtpPage(phone: s.uri.queryParameters['phone'] ?? ''),
        ),

        ShellRoute(
          navigatorKey: GlobalKey<NavigatorState>(),
          builder: (context, state, child) => AppShell(child: child),
          routes: [
            GoRoute(
              path: AppRoutes.home,
              name: 'home',
              pageBuilder: (c, s) => _fadePage(const HomePage(), s),
            ),
            GoRoute(
              path: AppRoutes.explore,
              name: 'explore',
              pageBuilder: (c, s) => _fadePage(const CategoriesPage(), s),
            ),
            GoRoute(
              path: AppRoutes.cart,
              name: 'cart',
              pageBuilder: (c, s) => _fadePage(const CartPage(), s),
            ),
            GoRoute(
              path: AppRoutes.orders,
              name: 'orders',
              pageBuilder: (c, s) => _fadePage(const OrdersPage(), s),
            ),
            GoRoute(
              path: AppRoutes.account,
              name: 'account',
              pageBuilder: (c, s) => _fadePage(const AccountPage(), s),
            ),
          ],
        ),

        GoRoute(
          path: AppRoutes.catalog,
          name: 'catalog',
          builder: (c, s) => CatalogPage(
            categoryId: s.uri.queryParameters['categorie'],
            title: s.uri.queryParameters['titre'],
          ),
        ),
        GoRoute(
          path: AppRoutes.search,
          name: 'search',
          builder: (c, s) => const SearchPage(),
        ),
        GoRoute(
          path: '${AppRoutes.product}/:id',
          name: 'product',
          pageBuilder: (c, s) => _fadePage(
            ProductDetailPage(productId: s.pathParameters['id'] ?? ''),
            s,
          ),
        ),
        GoRoute(
          path: '${AppRoutes.builder}/:id',
          name: 'builder',
          pageBuilder: (c, s) => _fadePage(
            FoodBuilderPage(
              productId: s.pathParameters['id'] ?? '',
              variantId: s.uri.queryParameters['variantId'],
              cartItemId: s.uri.queryParameters['cartItemId'],
              quantity:
                  int.tryParse(s.uri.queryParameters['quantity'] ?? '') ?? 1,
            ),
            s,
          ),
        ),

        // Addresses & checkout
        GoRoute(
          path: AppRoutes.addresses,
          name: 'addresses',
          builder: (c, s) => const AddressesPage(),
        ),
        GoRoute(
          path: AppRoutes.addressEdit,
          name: 'addressEdit',
          builder: (c, s) =>
              AddressEditPage(addressId: s.uri.queryParameters['id']),
        ),
        GoRoute(
          path: AppRoutes.zoneUnavailable,
          name: 'zoneUnavailable',
          builder: (c, s) =>
              ZoneUnavailablePage(zoneName: s.uri.queryParameters['zone']),
        ),
        GoRoute(
          path: AppRoutes.checkout,
          name: 'checkout',
          builder: (c, s) => const CheckoutPage(),
        ),
        GoRoute(
          path: AppRoutes.payment,
          name: 'payment',
          builder: (c, s) =>
              PaymentPage(orderId: s.uri.queryParameters['commande']),
        ),
        GoRoute(
          path: '${AppRoutes.payment}/:id',
          name: 'paymentProviderReturn',
          builder: (c, s) => PaymentPage(orderId: s.pathParameters['id']),
        ),
        GoRoute(
          path: AppRoutes.legacyPayment,
          redirect: (c, s) => s.uri.replace(path: AppRoutes.payment).toString(),
        ),
        GoRoute(
          path: '${AppRoutes.legacyPayment}/:id',
          redirect: (c, s) => s.uri
              .replace(
                path:
                    '${AppRoutes.payment}/${Uri.encodeComponent(s.pathParameters['id']!)}',
              )
              .toString(),
        ),
        GoRoute(
          path: '${AppRoutes.orderConfirmed}/:id',
          name: 'orderConfirmed',
          builder: (c, s) =>
              OrderConfirmedPage(orderId: s.pathParameters['id'] ?? ''),
        ),

        // Orders tracking & detail
        GoRoute(
          path: '${AppRoutes.tracking}/:id',
          name: 'tracking',
          builder: (c, s) =>
              OrderTrackingPage(orderId: s.pathParameters['id'] ?? ''),
        ),
        GoRoute(
          path: '${AppRoutes.orderDetail}/:id',
          name: 'orderDetail',
          builder: (c, s) =>
              OrderDetailPage(orderId: s.pathParameters['id'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.helpCenter,
          name: 'helpCenter',
          builder: (c, s) => const HelpCenterPage(),
        ),
        GoRoute(
          path: AppRoutes.claim,
          name: 'claim',
          builder: (c, s) =>
              ClaimPage(orderId: s.uri.queryParameters['commande']),
        ),
        GoRoute(
          path: '${AppRoutes.ticket}/:id',
          name: 'ticket',
          builder: (c, s) => TicketPage(ticketId: s.pathParameters['id'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.notifications,
          name: 'notifications',
          builder: (c, s) => const NotificationsPage(),
        ),
        GoRoute(
          path: AppRoutes.privacy,
          name: 'privacy',
          builder: (c, s) => const PrivacyPage(),
        ),
        GoRoute(
          path: AppRoutes.profile,
          name: 'profile',
          builder: (c, s) => const ProfilePage(),
        ),
        GoRoute(
          path: AppRoutes.settings,
          name: 'settings',
          builder: (c, s) => const SettingsPage(),
        ),
        GoRoute(
          path: AppRoutes.favorites,
          name: 'favorites',
          builder: (c, s) => const FavoritesPage(),
        ),
        GoRoute(
          path: AppRoutes.coupons,
          name: 'coupons',
          builder: (c, s) => const CouponsPage(),
        ),
        GoRoute(
          path: AppRoutes.rewards,
          name: 'rewards',
          builder: (c, s) => const RewardsPage(),
        ),
        GoRoute(
          path: AppRoutes.referral,
          name: 'referral',
          // Not ready for launch (see docs/audits/EXPRESS_UI_TEST_20261117.md):
          // old links land on the account instead of a half-built page.
          redirect: (c, s) => AppRoutes.account,
          builder: (c, s) => const ReferralPage(),
        ),
        GoRoute(
          path: AppRoutes.reorder,
          name: 'reorder',
          builder: (c, s) => const ReorderPage(),
        ),
        GoRoute(
          path: AppRoutes.reviews,
          name: 'reviews',
          builder: (c, s) =>
              ReviewsPage(orderId: s.uri.queryParameters['commande']),
        ),
        GoRoute(
          path: AppRoutes.dietPrefs,
          name: 'dietPrefs',
          builder: (c, s) => const DietPreferencesPage(),
        ),
        GoRoute(
          path: AppRoutes.cakeBuilder,
          name: 'cakeBuilder',
          builder: (c, s) => CakeBuilderPage(
            productId: s.uri.queryParameters['productId'],
            variantId: s.uri.queryParameters['variantId'],
          ),
        ),

        GoRoute(
          path: AppRoutes.groupOrder,
          name: 'groupOrder',
          // Not ready for launch (see docs/audits/EXPRESS_UI_TEST_20261117.md):
          // old links land on the account instead of a half-built page.
          redirect: (c, s) => AppRoutes.account,
          builder: (c, s) => const GroupOrderPage(),
        ),
        GoRoute(
          path: AppRoutes.scheduled,
          name: 'scheduled',
          builder: (c, s) => const ScheduledMealsPage(),
        ),
        GoRoute(
          path: AppRoutes.aiAssistant,
          name: 'aiAssistant',
          builder: (c, s) => const AiAssistantPage(),
        ),
        GoRoute(
          path: AppRoutes.subscriptions,
          name: 'subscriptions',
          builder: (c, s) => const SubscriptionsPage(),
        ),
        GoRoute(
          path: AppRoutes.voiceOrder,
          name: 'voiceOrder',
          // Not ready for launch (see docs/audits/EXPRESS_UI_TEST_20261117.md):
          // old links land on the account instead of a half-built page.
          redirect: (c, s) => AppRoutes.account,
          builder: (c, s) => const VoiceOrderPage(),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.home),
          title: const Text('Page introuvable'),
        ),
        body: Center(
          child: ElevatedButton.icon(
            onPressed: () => context.go(AppRoutes.home),
            icon: const Icon(Icons.home_outlined),
            label: const Text('Retour à l’accueil'),
          ),
        ),
      ),
    );
  }
}
