import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/account/account_page.dart';
import 'package:miadounou/features/orders/active_order_banner.dart';
import 'package:miadounou/main.dart';
import 'package:provider/provider.dart';

import 'fixtures/mock_repositories.dart';

/// Liste des commandes retenue tant que le test ne la libère pas.
class _GatedOrders extends MockOrderRepository {
  final gate = Completer<void>();
  int reads = 0;
  @override
  Future<OrderPageResult<CustomerOrder>> fetchPage({String? before}) async {
    reads++;
    await gate.future;
    return super.fetchPage(before: before);
  }
}

void main() {
  testWidgets(
    'UX-01 : session restaurée → chargements lancés une fois, « — » puis valeurs serveur',
    (tester) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final orderRepo = _GatedOrders();
      final session = SessionController(
        auth: MockAuthRepository(),
        delivery: MockDeliveryRepository(),
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: session),
            ChangeNotifierProvider(
              create: (_) => CatalogController(MockCatalogRepository()),
            ),
            ChangeNotifierProvider(
              create: (_) => CartController(
                cart: MockCartRepository(),
                pricing: MockPricingRepository(),
              ),
            ),
            ChangeNotifierProvider(create: (_) => OrderController(orderRepo)),
            ChangeNotifierProvider(
              create: (_) => EngagementController(MockEngagementRepository()),
            ),
          ],
          child: const DeliveryContext(
            child: MaterialApp(
              home: Column(
                children: [
                  ActiveOrderBanner(),
                  Expanded(child: AccountPage()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(orderRepo.reads, 0, reason: 'invité : rien à charger');

      // Restauration : la session devient authentifiée.
      session.user = await MockAuthRepository().fetchCurrentUser();
      session.isAuthenticated = true;
      session.notifyListeners();
      await tester.pump();
      session.notifyListeners();
      await tester.pump();
      expect(
        orderRepo.reads,
        1,
        reason: 'une seule lecture malgré 2 notifications',
      );
      expect(
        find.byKey(const ValueKey('home-track-active-order')),
        findsNothing,
      );
      expect(find.text('—'), findsWidgets);

      orderRepo.gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('home-track-active-order')),
        findsOneWidget,
      );
      expect(find.text('—'), findsNothing);
    },
  );
}
