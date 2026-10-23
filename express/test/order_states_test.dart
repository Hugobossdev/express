import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/features/orders/order_tracking_page.dart';

Future<DemoOrder> decode({
  String status = 'CREATED',
  String payment = 'PENDING',
  String production = 'NOT_STARTED',
  String delivery = 'UNASSIGNED',
}) async {
  final api = HttpApiClient(
    baseUrl: 'https://example.test/api/v1',
    client: MockClient(
      (_) async => http.Response(
        jsonEncode({
          'id': 'order',
          'status': status,
          'paymentStatus': payment,
          'productionStatus': production,
          'deliveryStatus': delivery,
          'items': [],
        }),
        200,
      ),
    ),
  );
  api.accessToken = 'test';
  return (await HttpOrderRepository(api).fetchOrder('order'))!;
}

void main() {
  test('every adopted Core status keeps a distinct client value', () async {
    final orders = <OrderStatus>{};
    for (final value in [
      'CREATED',
      'CONFIRMED',
      'FULFILLING',
      'COMPLETED',
      'CANCELED',
    ]) {
      orders.add((await decode(status: value)).status);
    }
    expect(orders.length, 5);
    expect(orders, isNot(contains(OrderStatus.unknown)));
    final payments = <PaymentStatus>{};
    for (final value in [
      'PENDING',
      'PROCESSING',
      'SUCCEEDED',
      'FAILED',
      'CANCELED',
      'PARTIALLY_REFUNDED',
      'REFUNDED',
    ]) {
      payments.add((await decode(payment: value)).paymentStatus);
    }
    expect(payments.length, 7);
    expect(payments, isNot(contains(PaymentStatus.unknown)));
    final productions = <ProductionStatus>{};
    for (final value in [
      'NOT_STARTED',
      'QUEUED',
      'PREPARING',
      'READY',
      'HANDED_OFF',
      'CANCELED',
    ]) {
      productions.add((await decode(production: value)).productionStatus);
    }
    expect(productions.length, 6);
    expect(productions, isNot(contains(ProductionStatus.unknown)));
    final deliveries = <DeliveryStatus>{};
    for (final value in [
      'UNASSIGNED',
      'OFFERED',
      'ASSIGNED',
      'TO_PICKUP',
      'AT_PICKUP',
      'PICKED_UP',
      'TO_DROPOFF',
      'ARRIVED',
      'DELIVERED',
      'FAILED',
      'RETURN_REQUIRED',
    ]) {
      deliveries.add((await decode(delivery: value)).deliveryStatus);
    }
    expect(deliveries.length, 11);
    expect(deliveries, isNot(contains(DeliveryStatus.unknown)));
  });
  test('cancellation and partial refund stay independent through copy and serialization', () async {
    final order = await decode(
      status: 'CANCELED',
      payment: 'PARTIALLY_REFUNDED',
      production: 'CANCELED',
    );
    final restored = DemoOrder.fromJson(order.copyWith().toJson());
    expect(restored.status, OrderStatus.canceled);
    expect(restored.isTerminated, true);
    expect(restored.deliveryStatus, DeliveryStatus.waiting);
    expect(restored.paymentStatus, PaymentStatus.partiallyRefunded);
    expect(restored.productionStatus, ProductionStatus.canceled);
  });
  test(
    'unknown values fail closed and assignment does not imply last mile',
    () async {
      final unknown = await decode(
        status: 'NEW',
        payment: 'NEW',
        production: 'NEW',
        delivery: 'NEW',
      );
      expect(unknown.status, OrderStatus.unknown);
      expect(unknown.paymentStatus, PaymentStatus.unknown);
      expect(unknown.productionStatus, ProductionStatus.unknown);
      expect(unknown.deliveryStatus, DeliveryStatus.unknown);
      final assigned = await decode(
        status: 'FULFILLING',
        production: 'READY',
        delivery: 'ASSIGNED',
      );
      expect(assigned.timelineIndex, 1);
      expect(
        (await decode(
          status: 'FULFILLING',
          delivery: 'DELIVERED',
        )).isTerminated,
        false,
      );
    },
  );
  testWidgets('detail renders the four independent labels', (tester) async {
    final order = await decode(
      status: 'CANCELED',
      payment: 'PARTIALLY_REFUNDED',
      production: 'CANCELED',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderStatesCard(order: order)),
      ),
    );
    expect(find.text('Annulée'), findsOneWidget);
    expect(find.text('Partiellement remboursé'), findsOneWidget);
    expect(find.text('Production annulée'), findsOneWidget);
    expect(find.text('En attente de coursier'), findsOneWidget);
  });
}
