import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/features/orders/express_tracking.dart';

import 'express_tracking_test.dart' show order;

void main() {
  group('late order notice', () {
    final placed = DateTime(2026, 11, 16, 20, 58);

    CustomerOrder at(DateTime createdAt) {
      final o = order();
      return CustomerOrder(
        id: o.id,
        userId: o.userId,
        items: o.items,
        address: o.address,
        subtotal: o.subtotal,
        deliveryFee: o.deliveryFee,
        serviceFee: o.serviceFee,
        paymentMethodLabel: o.paymentMethodLabel,
        orderStatus: o.orderStatus,
        paymentStatus: o.paymentStatus,
        productionStatus: o.productionStatus,
        deliveryStatus: o.deliveryStatus,
        createdAt: createdAt,
        updatedAt: createdAt,
      );
    }

    test('a server delay alert marks the order late at once', () {
      const tracking = TrackingSnapshot(
        orderId: 'order',
        deliveryStatus: 'waiting',
        late: true,
      );
      expect(
        expressOrderLate(at(placed), tracking, 'preparing', placed),
        isTrue,
      );
    });

    test('without an alert, only an order open over two hours is late', () {
      final o = at(placed);
      expect(
        expressOrderLate(
          o,
          null,
          'preparing',
          placed.add(const Duration(minutes: 90)),
        ),
        isFalse,
      );
      expect(
        expressOrderLate(
          o,
          null,
          'preparing',
          placed.add(const Duration(hours: 24)),
        ),
        isTrue,
      );
      // Waiting for payment is the customer's step, not a kitchen delay.
      expect(
        expressOrderLate(
          o,
          null,
          'pending_payment',
          placed.add(const Duration(hours: 24)),
        ),
        isFalse,
      );
    });
  });

  group('API reads on a slow host', () {
    setUp(
      () => HttpApiClient.requestTimeout = const Duration(milliseconds: 50),
    );
    tearDown(() => HttpApiClient.requestTimeout = const Duration(seconds: 20));

    test('a read that times out once is retried and succeeds', () async {
      var calls = 0;
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient((request) async {
          calls++;
          if (calls == 1) {
            await Future<void>.delayed(const Duration(milliseconds: 200));
          }
          return http.Response('{"data":{"ok":true}}', 200);
        }),
      );
      expect(await api.get('/delivery/zones'), {'ok': true});
      expect(calls, 2);
    });

    test('a write is never replayed after a timeout', () async {
      var calls = 0;
      final api = HttpApiClient(
        baseUrl: 'https://fixture.test/api/v1',
        client: MockClient((request) async {
          calls++;
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{"data":{}}', 200);
        }),
      );
      await expectLater(
        api.post('/orders', body: {}),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 1);
    });
  });
}
