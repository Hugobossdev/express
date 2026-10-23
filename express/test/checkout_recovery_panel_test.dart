import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/checkout_recovery.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/features/orders/checkout_recovery_panel.dart';

const pending = PendingCheckout(
  quoteId: '11111111-1111-4111-8111-111111111111',
  orderKey: '22222222-2222-4222-8222-222222222222',
  paymentKey: '33333333-3333-4333-8333-333333333333',
  resolveKey: '44444444-4444-4444-8444-444444444444',
);

class RecoverableOrders extends MockOrderRepository
    implements CheckoutRecoveryRepository {
  Future<PendingCheckout?> next = Future.value(pending);
  int resolutions = 0;
  int recoveries = 0;
  @override
  Future<PendingCheckout?> pendingCheckout() => next;
  @override
  Future<DemoOrder> recoverCheckout() async {
    recoveries++;
    throw StateError('Not used by this test');
  }

  @override
  Future<DemoOrder?> resolveCheckout() async {
    resolutions++;
    return null;
  }

  @override
  Future<void> acknowledgeCheckout(String id) async {}
}

SessionController session() {
  final value = SessionController(
    auth: MockAuthRepository(),
    delivery: MockDeliveryRepository(),
  );
  value.isAuthenticated = true;
  value.user = AppUser(
    id: 'owner',
    fullName: 'Test',
    phone: '',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );
  return value;
}

Widget app(
  SessionController session,
  RecoverableOrders repository, {
  Future<void> Function()? onResolved,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider<SessionController>.value(value: session),
    ChangeNotifierProvider(create: (_) => OrderController(repository)),
  ],
  child: MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          CheckoutRecoveryPanel(onResolved: onResolved),
          const Expanded(child: Text('Suite de la page')),
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'small viewport shows explicit actions, never auto-resumes, and closure requires confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = RecoverableOrders();
      var refreshed = false;
      await tester.pumpWidget(
        app(
          session(),
          repository,
          onResolved: () async {
            refreshed = true;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(repository.recoveries, 0);
      expect(repository.resolutions, 0);
      await tester.ensureVisible(
        find.widgetWithText(OutlinedButton, 'Vérifier et clôturer'),
      );
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Vérifier et clôturer'),
      );
      await tester.pumpAndSettle();
      expect(repository.resolutions, 0);
      await tester.tap(find.widgetWithText(TextButton, 'Conserver'));
      await tester.pumpAndSettle();
      expect(repository.resolutions, 0);
      await tester.tap(
        find.widgetWithText(OutlinedButton, 'Vérifier et clôturer'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Vérifier et clôturer'));
      await tester.pumpAndSettle();
      expect(repository.resolutions, 1);
      expect(refreshed, isTrue);
      expect(find.text('Reprendre la commande'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a late pending read cannot expose a previous account after logout',
    (tester) async {
      final completion = Completer<PendingCheckout?>();
      final repository = RecoverableOrders()..next = completion.future;
      final identity = session();
      await tester.pumpWidget(app(identity, repository));
      await tester.pump();
      final signingOut = identity.signOut();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await signingOut;
      await tester.pump();
      completion.complete(pending);
      await tester.pumpAndSettle();
      expect(find.text('Reprise de commande'), findsNothing);
      expect(find.text('Reprendre la commande'), findsNothing);
      expect(repository.recoveries, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
