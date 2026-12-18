import 'fixtures/api_fixtures.dart';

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
            encodeApiFixture({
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
      await tester.scrollUntilVisible(find.text('Reprendre le paiement'), 250);
      expect(find.text('Reprendre le paiement'), findsOneWidget);
      final cancel = find.text('Annuler la commande');
      await tester.ensureVisible(cancel);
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
      expect(find.text('Reprendre le paiement'), findsNothing);
      expect(find.text('Commande annulée.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    'the cancellation message says how the refund is handled, by payment state',
    (tester) async {
      const cases = {
        'SUCCEEDED': 'Commande annulée. Ton remboursement est traité manuellement par notre équipe : le statut du paiement passera à « Remboursé » une fois effectué.',
        'PROCESSING': 'Commande annulée. Si ton compte a été débité, notre équipe vérifie et te rembourse.',
      };
      for (final MapEntry(key: paymentStatus, value: message)
          in cases.entries) {
        var cancelled = false;
        final api = HttpApiClient(
          baseUrl: 'https://api.example.test/api/v1',
          client: MockClient((request) async {
            if (request.method == 'POST') cancelled = true;
            return http.Response(
              encodeApiFixture({
                'data': {
                  'id': 'order-1',
                  'status': cancelled
                      ? 'CANCELED'
                      : paymentStatus == 'SUCCEEDED'
                      ? 'CONFIRMED'
                      : 'CREATED',
                  // Le serveur garde SUCCEEDED jusqu'à la confirmation du remboursement par l'équipe.
                  'paymentStatus': cancelled && paymentStatus != 'SUCCEEDED'
                      ? 'CANCELED'
                      : paymentStatus,
                  'paymentMethod': 'saspay',
                  'productionStatus': 'NOT_STARTED',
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
        final cancel = find.text('Annuler la commande');
        await tester.scrollUntilVisible(cancel, 250);
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirmer l’annulation'));
        await tester.pumpAndSettle();
        expect(cancelled, isTrue, reason: paymentStatus);
        expect(find.text(message), findsOneWidget, reason: paymentStatus);
        await tester.pumpWidget(const SizedBox.shrink());
        controller.dispose();
      }
    },
  );
}
