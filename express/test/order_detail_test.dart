import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';
import 'package:miadounou/theme.dart';

void main() {
  testWidgets(
    'direct order detail retries loading and applies server cancellation',
    (tester) async {
      var fail = true;
      var cancelled = false;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          if (request.method == 'GET' && fail) return http.Response('{}', 503);
          if (request.method == 'POST') {
            expect(request.url.path, '/api/v1/orders/order-1/cancel');
            cancelled = true;
          }
          return http.Response(
            jsonEncode({
              'data': {
                'id': 'order-1',
                'status': cancelled ? 'CANCELED' : 'CREATED',
                'paymentStatus': 'PENDING',
                'productionStatus': 'QUEUED',
                'deliveryStatus': 'UNASSIGNED',
                'items': [],
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      api.accessToken = 'token';
      final controller = OrderController(HttpOrderRepository(api));
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: controller,
          child: MaterialApp(
            theme: lightTheme,
            home: const OrderDetailPage(orderId: 'order-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chargement impossible'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Reprendre le paiement sécurisé'),
        250,
      );
      expect(find.text('Reprendre le paiement sécurisé'), findsOneWidget);
      final cancel = find.text('Annuler la commande');
      await tester.scrollUntilVisible(cancel, 150);
      await tester.pumpAndSettle();
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conserver'));
      await tester.pumpAndSettle();
      expect(cancelled, isFalse);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmer l’annulation'));
      await tester.pumpAndSettle();
      expect(cancelled, isTrue);
      expect(controller.byId('order-1')!.isTerminated, isTrue);
      expect(find.text('Reprendre le paiement sécurisé'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );
}
