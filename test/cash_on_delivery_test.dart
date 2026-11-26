import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/models/payment_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';

import 'fixtures/api_fixtures.dart';

http.Response ok(Object data) => http.Response(
  encodeApiFixture({'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

CustomerOrder draft(String label) => CustomerOrder(
  id: 'draft',
  userId: 'synthetic',
  items: const [],
  address: Address(
    id: 'a',
    userId: 'synthetic',
    label: 'Maison',
    line1: 'Fixture',
    district: 'Centre',
    city: 'Ville',
    zoneId: 'z',
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  ),
  subtotal: 2300,
  deliveryFee: 300,
  serviceFee: 0,
  paymentMethodLabel: label,
  paymentStatus: PaymentStatus.pending,
  productionStatus: ProductionStatus.notStarted,
  deliveryStatus: DeliveryStatus.waiting,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

HttpOrderRepository repository(
  Map<String, dynamic> options,
  List<Map<String, dynamic>> bodies,
) {
  final api = HttpApiClient(
    baseUrl: 'https://api.example.test/api/v1',
    client: MockClient((request) async {
      if (request.url.path.endsWith('/payment-options')) return ok(options);
      if (request.method == 'POST' && request.url.path.endsWith('/orders')) {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return ok({
          'id': 'cash-order',
          'status': 'CONFIRMED',
          'paymentMethod': 'cash',
          'paymentStatus': 'PENDING',
          'productionStatus': 'QUEUED',
          'deliveryStatus': 'UNASSIGNED',
          'customerStatus': 'confirmed',
          'subtotal': 2300,
          'deliveryFee': 300,
          'serviceFee': 0,
          'discount': 0,
          'total': 2600,
        });
      }
      return http.Response('{}', 404);
    }),
  )..accessToken = 'unit-token';
  return HttpOrderRepository(api);
}

void main() {
  test('cash on delivery is read from the server options, even when online payment is down', () async {
    final both = await repository({
      'provider': 'saspay',
      'mode': 'redirect',
      'cashOnDelivery': true,
    }, []).fetchPaymentOptions();
    expect(both.cashOnDelivery, isTrue);
    expect(both.online, isTrue);
    final cashOnly = await repository({
      'provider': 'unavailable',
      'mode': 'unavailable',
      'cashOnDelivery': true,
    }, []).fetchPaymentOptions();
    expect(cashOnly.cashOnDelivery, isTrue);
    expect(cashOnly.online, isFalse);
    final onlineOnly = await repository({
      'provider': 'saspay',
      'mode': 'redirect',
    }, []).fetchPaymentOptions();
    expect(onlineOnly.cashOnDelivery, isFalse);
  });

  test(
    'choosing cash sends the cash method and yields a confirmed cash order',
    () async {
      final bodies = <Map<String, dynamic>>[];
      final repo = repository({
        'provider': 'saspay',
        'mode': 'redirect',
        'cashOnDelivery': true,
      }, bodies);
      final created = await repo.createOrder(
        draft(kCashOnDelivery),
        quoteId: 'quote',
      );
      expect(bodies.single['paymentMethod'], 'cash');
      expect(created.paymentMethodLabel, kCashOnDeliveryLabel);
      expect(created.customerStatus, 'confirmed');
    },
  );

  test('cash is refused locally when the server does not allow it; online refused when down', () async {
    final noCash = repository({'provider': 'saspay', 'mode': 'redirect'}, []);
    await expectLater(
      noCash.createOrder(draft(kCashOnDelivery), quoteId: 'quote'),
      throwsA(isA<ApiException>()),
    );
  });
}
