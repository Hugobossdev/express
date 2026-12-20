import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/notifications/notification_listener.dart'
    as push;
import 'package:miadounou/core/notifications/notification_models.dart';
import 'package:miadounou/core/notifications/notification_service.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/nav.dart';

import 'fixtures/mock_repositories.dart';

const _click = ParsedNotification(
  title: 'Commande prête',
  body: 'Retrouve le suivi',
  event: 'ORDER_READY',
  action: 'TRACK_ORDER',
  data: {},
  orderId: 'order-1',
);

void main() {
  testWidgets('NOTIF-03 : un clic en attente ne passe pas à un autre compte', (
    tester,
  ) async {
    final service = NotificationService();
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    final engagement = EngagementController(MockEngagementRepository());
    final router = GoRouter(
      initialLocation: '/profil',
      routes: [
        GoRoute(path: '/profil', builder: (_, _) => const Text('Profil')),
        GoRoute(
          path: '${AppRoutes.tracking}/:id',
          builder: (_, state) => Text('Suivi ${state.pathParameters['id']}'),
        ),
      ],
    );
    AppRouter.router = router;
    // Compte A connecté mais profil à compléter : le clic reste en attente.
    session.isAuthenticated = true;
    session.user = null;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider.value(value: engagement),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) =>
              push.NotificationListener(service: service, child: child!),
        ),
      ),
    );
    service.onOpen!(_click);
    await tester.pumpAndSettle();
    expect(find.text('Profil'), findsOneWidget);

    // Déconnexion, puis connexion d'un autre compte au profil complet.
    session.isAuthenticated = false;
    session.notifyListeners();
    await tester.pumpAndSettle();
    session.isAuthenticated = true;
    session.user = AppUser(
      id: 'u2',
      fullName: 'Autre Compte',
      phone: '+22501020304',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
    session.notifyListeners();
    await tester.pumpAndSettle();

    expect(find.text('Suivi order-1'), findsNothing);
    expect(find.text('Profil'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
    engagement.dispose();
  });

  testWidgets(
    'NOTIF-04 : un clic reçu hors connexion s’ouvre après la connexion',
    (tester) async {
      final service = NotificationService();
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      final engagement = EngagementController(MockEngagementRepository());
      final router = GoRouter(
        initialLocation: '/accueil',
        routes: [
          GoRoute(path: '/accueil', builder: (_, _) => const Text('Accueil')),
          GoRoute(
            path: AppRoutes.login,
            builder: (_, _) => const Text('Connexion'),
          ),
          GoRoute(
            path: '${AppRoutes.tracking}/:id',
            builder: (_, state) => Text('Suivi ${state.pathParameters['id']}'),
          ),
        ],
      );
      AppRouter.router = router;
      // Comme main.dart : l'arbre privé est recréé à chaque frontière de session.
      Widget app(int revision) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider.value(value: engagement),
        ],
        child: MaterialApp.router(
          key: ValueKey(revision),
          routerConfig: router,
          builder: (_, child) =>
              push.NotificationListener(service: service, child: child!),
        ),
      );
      await tester.pumpWidget(app(0));
      service.onOpen!(_click);
      await tester.pumpAndSettle();
      expect(find.text('Connexion'), findsOneWidget);

      session.isAuthenticated = true;
      session.user = AppUser(
        id: 'u1',
        fullName: 'Awa Koné',
        phone: '+22501020304',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );
      session.notifyListeners();
      await tester.pumpWidget(app(1));
      router.go('/accueil');
      await tester.pumpAndSettle();

      expect(find.text('Suivi order-1'), findsOneWidget);
      expect(service.pendingOpen, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      session.dispose();
      engagement.dispose();
    },
  );
}
