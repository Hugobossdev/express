import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/payment_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';

import 'fixtures/mock_repositories.dart';

// A failed cash order, cancelled by the server in the same step, while the
// parcel is still on its way back to the kitchen.
const _cancelledCashFailure = {
  'deliveryStatus': 'RETURN_REQUIRED',
  'customerStatus': 'cancelled',
  'failureReason': 'CUSTOMER_UNREACHABLE',
};

class _TrackingOrders extends MockOrderRepository {
  _TrackingOrders(this.order, this.snapshot);
  final CustomerOrder order;
  final TrackingSnapshot snapshot;
  @override
  Future<CustomerOrder?> fetchOrder(String id) async => order;
  @override
  Future<TrackingSnapshot> fetchTracking(String id) async => snapshot;
}

void main() {
  const online = 'Notre équipe va te contacter pour la suite.';
  const cash = 'Ta commande est annulée, rien ne t’a été encaissé.';

  test('each reason has its own sentence, then the next step', () {
    const reasons = {
      'CUSTOMER_UNREACHABLE': 'Le livreur n’a pas pu te joindre.',
      'ADDRESS_ISSUE': 'Le livreur n’a pas trouvé l’adresse.',
      'DAMAGED_ORDER': 'La commande a été abîmée pendant la livraison.',
      'OTHER': 'La livraison n’a pas pu aboutir.',
    };
    reasons.forEach((reason, why) {
      expect(deliveryFailureMessage(reason, cash: false), '$why $online');
      expect(deliveryFailureMessage(reason, cash: true), '$why $cash');
    });
  });

  test('a missing or unknown reason reads as other', () {
    for (final reason in [null, '', 'SOMETHING_NEW']) {
      expect(
        deliveryFailureMessage(reason, cash: false),
        'La livraison n’a pas pu aboutir. $online',
      );
    }
  });

  testWidgets('the failure box shows the message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: OrderTimeline(
          currentStep: -1,
          failed: true,
          failureMessage: deliveryFailureMessage('ADDRESS_ISSUE', cash: true),
        ),
      ),
    );
    expect(find.text('Échec de livraison'), findsOneWidget);
    expect(
      find.text('Le livreur n’a pas trouvé l’adresse. $cash'),
      findsOneWidget,
    );
  });

  test(
    'a cancelled cash order keeps its failure reason from the server',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({'data': _cancelledCashFailure}),
            200,
            headers: const {'content-type': 'application/json'},
          ),
        ),
      )..accessToken = 'access-1';
      final tracking = await HttpOrderRepository(api).fetchTracking('order-1');
      expect(tracking.customerStatus, 'cancelled');
      expect(tracking.failureReason, 'CUSTOMER_UNREACHABLE');
    },
  );

  testWidgets(
    'a cancelled cash order shows the failure reason, not a bare cancellation',
    (tester) async {
      final now = DateTime.utc(2026, 11, 20, 12);
      final order = CustomerOrder(
        id: 'synthetic-order',
        userId: 'synthetic',
        items: [],
        address: Address(
          id: 'address',
          userId: 'synthetic',
          label: 'Maison',
          line1: 'Fixture',
          district: 'Centre',
          city: 'Ville',
          zoneId: 'z',
          createdAt: now,
          updatedAt: now,
        ),
        subtotal: 1000,
        deliveryFee: 500,
        serviceFee: 0,
        paymentMethodLabel: kCashOnDeliveryLabel,
        paymentStatus: PaymentStatus.pending,
        orderStatus: OrderStatus.cancelled,
        productionStatus: ProductionStatus.handedOff,
        deliveryStatus: DeliveryStatus.returnRequired,
        createdAt: now,
        updatedAt: now,
        serverTotal: 1500,
      );
      final snapshot = TrackingSnapshot(
        orderId: order.id,
        deliveryStatus: 'RETURN_REQUIRED',
        customerStatus: 'cancelled',
        failureReason: 'CUSTOMER_UNREACHABLE',
      );
      final orders = OrderController(_TrackingOrders(order, snapshot))
        ..orders = [order]
        ..state = LoadState.ready
        ..tracking[order.id] = snapshot;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: orders,
          child: MaterialApp(home: OrderTrackingPage(orderId: order.id)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Échec de livraison'), findsOneWidget);
      expect(
        find.text('Le livreur n’a pas pu te joindre. $cash'),
        findsOneWidget,
      );
      expect(find.text('Cette commande a été annulée.'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
