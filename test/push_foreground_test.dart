import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/notifications/notification_listener.dart'
    as push;
import 'package:miadounou/core/notifications/notification_service.dart';
import 'package:miadounou/core/notifications/notification_models.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/engagement_controller.dart';

class FakeNotifications extends NotificationService {
  final controller = StreamController<ParsedNotification>.broadcast();
  @override
  Stream<ParsedNotification> get events => controller.stream;
}

void main() {
  testWidgets('foreground push is visible once and ignored outside a session', (
    tester,
  ) async {
    final service = FakeNotifications();
    final session = SessionController(
      auth: MockAuthRepository(),
      delivery: MockDeliveryRepository(),
    );
    final engagement = EngagementController(MockEngagementRepository());
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: session),
          ChangeNotifierProvider.value(value: engagement),
        ],
        child: MaterialApp(
          home: push.NotificationListener(
            service: service,
            child: const Scaffold(body: Text('Accueil')),
          ),
        ),
      ),
    );
    const notification = ParsedNotification(
      title: 'Commande prête',
      body: 'Retrouve le suivi',
      event: 'ORDER_READY',
      action: 'TRACK_ORDER',
      data: {},
      notificationId: 'n',
    );
    service.controller.add(notification);
    await tester.pumpAndSettle();
    expect(find.text('Commande prête\nRetrouve le suivi'), findsNothing);
    session.isAuthenticated = true;
    service.controller.add(notification);
    await tester.pumpAndSettle();
    expect(find.text('Commande prête\nRetrouve le suivi'), findsOneWidget);
    expect(find.text('Voir'), findsOneWidget);
    service.controller.add(notification);
    await tester.pumpAndSettle();
    expect(find.text('Commande prête\nRetrouve le suivi'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await service.controller.close();
    session.dispose();
    engagement.dispose();
  });
}
