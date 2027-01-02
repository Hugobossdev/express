import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';

import 'features/support/reviews_page.dart';

import 'package:flutter/material.dart';

import 'core/state/session_controller.dart';
import 'core/models/catalog_models.dart';

import 'package:go_router/go_router.dart';

import 'features/auth/otp_page.dart';
import 'features/budget/budget_page.dart';
import 'features/builder/compositions_page.dart';
import 'features/builder/food_builder_page.dart';
import 'features/account/favorites_page.dart';
import 'features/account/rewards_page.dart';
import 'features/account/contact_change_page.dart';
import 'features/account/sessions_page.dart';
import 'features/account/settings_pages.dart';
import 'features/address/addresses_page.dart';
import 'features/builder/cake_builder_page.dart';
import 'features/catalog/product_detail_page.dart';
import 'features/checkout/checkout_page.dart';
import 'features/checkout/payment_page.dart';
import 'features/orders/delivery_chat_page.dart';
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
import 'features/groups/create_group_page.dart';
import 'features/groups/edit_group_page.dart';
import 'features/groups/group_checkout_page.dart';
import 'features/groups/group_menu_page.dart';
import 'features/groups/group_page.dart';
import 'features/groups/group_scope.dart';
import 'features/groups/join_group_page.dart';
import 'features/groups/my_groups_page.dart';
import 'features/catalog/kitchen_menu_page.dart';
import 'features/meals/automation_page.dart';
import 'features/meals/meal_checkout_page.dart';
import 'features/meals/meal_edit_page.dart';
import 'features/meals/meal_scope.dart';
import 'features/meals/week_page.dart';
import 'features/subscription/plan_page.dart';
import 'features/subscription/subscription_page.dart';
import 'features/subscription/subscription_payment_page.dart';
import 'features/home/home_page.dart';
import 'features/orders/orders_page.dart';
import 'features/shell/app_shell.dart';
import 'features/startup/language_page.dart';
import 'features/startup/onboarding_page.dart';
import 'features/startup/splash_page.dart';
import 'features/startup/zone_page.dart';
import 'shared/widgets/app_back_button.dart';
import 'shared/widgets/motion.dart';
import 'features/upcoming/feature_pages.dart';

/// Route path constants. Use these instead of hard-coding route strings.
class AppRoutes {
  static String configure(
    Product product, {
    String? variantId,
    String? cartItemId,
    int quantity = 1,
    bool duplicate = false,
  }) {
    final query = {
      if (duplicate) 'copie': '1',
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

  static String openComposition(String productId, String id) => Uri(
    path: '$builder/$productId',
    queryParameters: {'composition': id},
  ).toString();

  /// Back to the choices a guest wanted to save, once signed in.
  static String resumeComposition(String productId) =>
      '$builder/$productId?reprise=1';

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
  /// SasPay return links and notifications already issued.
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
  static const String sessions = '/confidentialite/appareils';
  static const String profile = '/profil';
  static const String contactChange = '/profil/contact';
  static const String settings = '/parametres';

  // P2
  static const String cakeBuilder = '/cake-builder'; // EX-15
  static const String favorites = '/favoris'; // EX-16
  static const String compositions = '/compositions';
  static const String budget = '/budget';
  static const String groups = '/groupes';
  static const String group = '/groupe';
  static const String mealWeek = '/semaine';
  static const String mealEdit = '$mealWeek/repas';
  static const String mealMenu = '$mealEdit/plats';
  static String mealDish(String productId, {String? lineId}) =>
      '$mealEdit/plat/$productId${lineId == null ? '' : '?ligne=$lineId'}';
  static String mealOrder(String scheduleId, String monday) =>
      '$mealWeek/commander?serie=$scheduleId&semaine=$monday';
  static String mealAutomation(String scheduleId) =>
      '$mealWeek/automatique?serie=$scheduleId';
  static String mealIn(String scheduleId, String monday) =>
      '$mealEdit?serie=$scheduleId&semaine=$monday';
  static const String subscription = '/abonnement';
  static const String subscriptionPayment = '$subscription/paiement';
  static String plan(String id) => '$subscription/formule/$id';
  static const String groupNew = '$group/nouveau';
  static const String groupJoin = '$group/rejoindre';
  static String groupDish(String groupId, String productId, {String? lineId}) =>
      '$group/$groupId/plat/$productId${lineId == null ? '' : '?ligne=$lineId'}';
  static const String coupons = '/coupons'; // EX-18
  static const String reorder = '/recommander'; // EX-30
  static const String rewards = '/recompenses'; // EX-34
  static const String reviews = '/avis'; // EX-39
  static const String aiAssistant = '/assistant-ia'; // EX-43
}

CustomTransitionPage<void> _fadePage(Widget child, GoRouterState state) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, _, child) =>
          fadeThroughTransition(context, animation, child),
    );

/// Pushed detail screens. On iOS they keep the system push and its
/// edge-swipe back; elsewhere they rise into place.
Page<void> _risePage(Widget child, GoRouterState state) =>
    defaultTargetPlatform == TargetPlatform.iOS
    ? CupertinoPage<void>(key: state.pageKey, child: child)
    : CustomTransitionPage<void>(
        key: state.pageKey,
        child: child,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        transitionsBuilder: (context, animation, _, child) =>
            riseTransition(context, animation, child),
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
        // Login too: a stored session can finish restoring while it is shown.
        if (session.isAuthenticated &&
            (state.uri.path == AppRoutes.otp ||
                state.uri.path == AppRoutes.login)) {
          if (session.needsProfile) return AppRoutes.signup;
          // Every session change of this sign-in runs this again before the
          // page moves: forget the requested page only once the frame is drawn.
          final target = session.returnLocation;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (session.returnLocation == target) session.returnLocation = null;
          });
          return target ?? AppRoutes.home;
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
          AppRoutes.compositions,
          AppRoutes.groups,
          AppRoutes.group,
          AppRoutes.mealWeek,
          AppRoutes.subscription,
          AppRoutes.rewards,
          AppRoutes.coupons,
          AppRoutes.reorder,
          AppRoutes.cakeBuilder,
        ];
        final protected =
            state.uri.queryParameters.containsKey('composition') ||
            private.any(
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
          builder: (c, s) => const OtpPage(),
        ),

        // One navigator per tab: switching tabs keeps each tab's scroll
        // position and pushed pages (HIG tab bars). Catalogue and search
        // belong to Explorer, so the tab bar stays visible while browsing.
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.home,
                  name: 'home',
                  pageBuilder: (c, s) => _fadePage(const HomePage(), s),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.explore,
                  name: 'explore',
                  pageBuilder: (c, s) => _fadePage(const CategoriesPage(), s),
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
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.cart,
                  name: 'cart',
                  pageBuilder: (c, s) => _fadePage(const CartPage(), s),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.orders,
                  name: 'orders',
                  pageBuilder: (c, s) => _fadePage(const OrdersPage(), s),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.account,
                  name: 'account',
                  pageBuilder: (c, s) => _fadePage(const AccountPage(), s),
                ),
              ],
            ),
          ],
        ),

        GoRoute(
          path: '${AppRoutes.product}/:id',
          name: 'product',
          pageBuilder: (c, s) => _risePage(
            ProductDetailPage(
              productId: s.pathParameters['id'] ?? '',
              // Set by the card that opened the page; absent on a deep link.
              heroTag: s.extra is String ? s.extra : null,
            ),
            s,
          ),
        ),
        GoRoute(
          path: '${AppRoutes.builder}/:id',
          name: 'builder',
          pageBuilder: (c, s) => _risePage(FoodBuilderPage.fromRoute(s), s),
        ),

        // Addresses & checkout
        GoRoute(
          path: AppRoutes.addresses,
          name: 'addresses',
          builder: (c, s) =>
              AddressesPage(picking: s.uri.queryParameters['choix'] == '1'),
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
          path: '${AppRoutes.tracking}/:id/messages',
          name: 'deliveryMessages',
          builder: (c, s) =>
              DeliveryChatPage(orderId: s.pathParameters['id'] ?? ''),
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
          path: AppRoutes.contactChange,
          name: 'contactChange',
          builder: (c, s) => ContactChangePage(
            email: s.uri.queryParameters['canal'] == 'email',
          ),
        ),
        GoRoute(
          path: AppRoutes.sessions,
          name: 'sessions',
          builder: (c, s) => const SessionsPage(),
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
          path: AppRoutes.budget,
          name: 'budget',
          builder: (c, s) => const BudgetPage(),
        ),
        GoRoute(
          path: AppRoutes.compositions,
          name: 'compositions',
          builder: (c, s) => const CompositionsPage(),
        ),
        GoRoute(
          path: AppRoutes.groups,
          name: 'groups',
          builder: (c, s) => const MyGroupsPage(),
        ),
        GoRoute(
          path: AppRoutes.groupNew,
          name: 'groupNew',
          builder: (c, s) => const CreateGroupPage(),
        ),
        GoRoute(
          path: AppRoutes.groupJoin,
          name: 'groupJoin',
          builder: (c, s) {
            final code = s.uri.queryParameters['code'];
            return JoinGroupPage(key: ValueKey(code), code: code);
          },
        ),
        // Le groupe et le menu de sa cuisine, partagés par ses écrans.
        ShellRoute(
          builder: (c, s, child) {
            final id = s.pathParameters['id']!;
            return GroupScope(key: ValueKey(id), groupId: id, child: child);
          },
          routes: [
            GoRoute(
              path: '${AppRoutes.group}/:id',
              name: 'group',
              builder: (c, s) => const GroupPage(),
            ),
            GoRoute(
              path: '${AppRoutes.group}/:id/plats',
              name: 'groupMenu',
              builder: (c, s) => const GroupMenuPage(),
            ),
            GoRoute(
              path: '${AppRoutes.group}/:id/plat/:productId',
              name: 'groupDish',
              builder: (c, s) => GroupDishPage(
                productId: s.pathParameters['productId']!,
                lineId: s.uri.queryParameters['ligne'],
              ),
            ),
            GoRoute(
              path: '${AppRoutes.group}/:id/commander',
              name: 'groupCheckout',
              builder: (c, s) => const GroupCheckoutPage(),
            ),
            GoRoute(
              path: '${AppRoutes.group}/:id/modifier',
              name: 'groupEdit',
              builder: (c, s) => const EditGroupPage(),
            ),
          ],
        ),
        GoRoute(
          path: AppRoutes.mealWeek,
          name: 'mealWeek',
          builder: (c, s) => const WeekPage(),
        ),
        GoRoute(
          path: '${AppRoutes.mealWeek}/commander',
          name: 'mealOrder',
          builder: (c, s) => MealCheckoutPage(
            scheduleId: s.uri.queryParameters['serie'] ?? '',
            monday: s.uri.queryParameters['semaine'] ?? '',
          ),
        ),
        GoRoute(
          path: '${AppRoutes.mealWeek}/automatique',
          name: 'mealAutomation',
          builder: (c, s) =>
              AutomationPage(scheduleId: s.uri.queryParameters['serie'] ?? ''),
        ),
        GoRoute(
          path: AppRoutes.subscription,
          name: 'subscription',
          builder: (c, s) => const SubscriptionPage(),
        ),
        GoRoute(
          path: AppRoutes.subscriptionPayment,
          name: 'subscriptionPayment',
          builder: (c, s) => const SubscriptionPaymentPage(),
        ),
        GoRoute(
          path: '${AppRoutes.subscription}/formule/:id',
          name: 'plan',
          builder: (c, s) => PlanPage(planId: s.pathParameters['id']!),
        ),
        // Un repas en cours d'écriture et le menu de sa cuisine, partagés par ses écrans.
        ShellRoute(
          builder: (c, s, child) => MealScope(uri: s.uri, child: child),
          routes: [
            GoRoute(
              path: AppRoutes.mealEdit,
              name: 'mealEdit',
              builder: (c, s) => const MealEditPage(),
            ),
            GoRoute(
              path: AppRoutes.mealMenu,
              name: 'mealMenu',
              builder: (c, s) => const KitchenMenuPage(
                header: 'Choisis les plats de ce repas.',
                fallback: AppRoutes.mealEdit,
              ),
            ),
            GoRoute(
              path: '${AppRoutes.mealEdit}/plat/:productId',
              name: 'mealDish',
              builder: (c, s) => FoodBuilderPage(
                productId: s.pathParameters['productId']!,
                mealLineId: s.uri.queryParameters['ligne'],
              ),
            ),
          ],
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
          path: AppRoutes.cakeBuilder,
          name: 'cakeBuilder',
          builder: (c, s) => CakeBuilderPage(
            productId: s.uri.queryParameters['productId'],
            variantId: s.uri.queryParameters['variantId'],
          ),
        ),

        GoRoute(
          path: AppRoutes.aiAssistant,
          name: 'aiAssistant',
          builder: (c, s) => const AiAssistantPage(),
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
