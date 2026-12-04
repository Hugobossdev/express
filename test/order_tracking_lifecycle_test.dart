import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:latlong2/latlong.dart';
import 'package:miadounou/features/orders/delivery_map.dart';
import 'package:miadounou/features/orders/express_tracking.dart';
import 'package:miadounou/features/orders/orders_page.dart';

import 'express_tracking_test.dart' show order;
import 'fixtures/mock_repositories.dart';

CustomerOrder _at(CustomerOrder o, DateTime updatedAt, {String? slot}) =>
    CustomerOrder(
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
      customerStatus: o.customerStatus,
      slot: slot,
      createdAt: o.createdAt,
      updatedAt: updatedAt,
    );

/// Serves queued answers so a slow, older response can land after a newer one.
class _QueuedOrders extends MockOrderRepository {
  final List<CustomerOrder> answers = [];
  final List<OrderPageResult<CustomerOrder>> pages = [];
  bool failTracking = false;
  TrackingSnapshot snapshot = const TrackingSnapshot(
    orderId: 'order',
    deliveryStatus: 'PICKED_UP',
    courierFirstName: 'Awa',
    courierVehicleType: 'MOTORCYCLE',
    late: true,
  );
  @override
  Future<CustomerOrder?> fetchOrder(String id) async => answers.removeAt(0);
  @override
  Future<OrderPageResult<CustomerOrder>> fetchPage({String? before}) async =>
      pages.removeAt(0);
  @override
  Future<TrackingSnapshot> fetchTracking(String id) async {
    if (failTracking) throw Exception('network');
    return snapshot;
  }
}

void main() {
  group('status explanation', () {
    const courier = TrackingSnapshot(
      orderId: 'order',
      deliveryStatus: 'AT_PICKUP',
      courierFirstName: 'Awa',
      courierVehicleType: 'MOTORCYCLE',
    );

    test('waiting for the kitchen is told apart from an accepted order', () {
      final waiting = order(production: ProductionStatus.notStarted);
      expect(
        expressStatusDetail(waiting, null, 'confirmed'),
        'La cuisine vérifie ta commande avant de la lancer.',
      );
      expect(
        expressStatusDetail(order(), null, 'confirmed'),
        'La cuisine a accepté ta commande, elle va être préparée.',
      );
      expect(
        expressStatusDetail(
          _at(order(), DateTime(2026), slot: '05/12 · 12h30'),
          null,
          'confirmed',
        ),
        contains('Livraison programmée : 05/12 · 12h30'),
      );
    });

    test('a ready order says when a courier is still being searched', () {
      final ready = order(production: ProductionStatus.ready);
      expect(
        expressStatusDetail(ready, null, 'ready'),
        'Ta commande est prête. Nous cherchons un livreur.',
      );
    });

    test('courier steps use the raw delivery state and the first name', () {
      expect(
        expressStatusDetail(order(), courier, 'assigned_to_delivery'),
        'Awa est à la cuisine et récupère ta commande.',
      );
      const arrived = TrackingSnapshot(
        orderId: 'order',
        deliveryStatus: 'ARRIVED',
      );
      expect(
        expressStatusDetail(order(), arrived, 'on_the_way'),
        'Ton livreur est à ton adresse.',
      );
    });

    test('finished orders need no explanation', () {
      for (final s in ['delivered', 'cancelled', 'delivery_failed', 'x']) {
        expect(expressStatusDetail(order(), null, s), isNull, reason: s);
      }
    });
  });

  group('arrival line', () {
    final planned = DateTime(2026, 12, 4, 12, 47, 30);
    final tracking = TrackingSnapshot(
      orderId: 'order',
      deliveryStatus: 'UNASSIGNED',
      estimatedDeliveryAt: planned,
      deliveredAt: DateTime(2026, 12, 4, 12, 52),
    );

    test('the server forecast reads as a 10-minute range', () {
      expect(
        expressArrivalText(tracking, 'preparing', DateTime(2026, 12, 4, 12)),
        'Arrivée estimée : 12h45–12h55',
      );
    });

    test('a forecast left behind is said, not silently shown', () {
      expect(
        expressArrivalText(tracking, 'on_the_way', DateTime(2026, 12, 4, 13)),
        'Heure prévue dépassée (12h45)',
      );
    });

    test('delivered shows the real time; no forecast means no line', () {
      expect(
        expressArrivalText(tracking, 'delivered', DateTime(2026, 12, 4, 13)),
        'Livrée à 12h52',
      );
      expect(
        expressArrivalText(null, 'preparing', DateTime(2026, 12, 4, 12)),
        isNull,
      );
      expect(
        expressArrivalText(tracking, 'cancelled', DateTime(2026, 12, 4, 12)),
        isNull,
      );
    });
  });

  testWidgets('the list badge says what the tracking page says', (
    tester,
  ) async {
    // Cash order being prepared: payment is still pending (collected at the
    // door) but the server status is "preparing", not "payment pending".
    final cash = order(
      customerStatus: 'preparing',
      payment: PaymentStatus.pending,
      production: ProductionStatus.preparing,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OrderStatusPill(order: cash)),
      ),
    );
    expect(find.text(expressStatusLabel('preparing')), findsOneWidget);
    expect(find.text('Paiement en attente'), findsNothing);
  });

  group('OrderController', () {
    test('an older response never rolls a newer order back', () async {
      final repo = _QueuedOrders();
      final c = OrderController(repo);
      final newer = _at(
        order(production: ProductionStatus.preparing),
        DateTime(2026, 12, 4, 12, 10),
      );
      final older = _at(order(), DateTime(2026, 12, 4, 12));
      repo.answers.addAll([newer, older]);
      await c.refreshOrder('order');
      await c.refreshOrder('order');
      expect(c.byId('order')!.productionStatus, ProductionStatus.preparing);
      // A slow list read is held to the same rule.
      repo.pages.add(OrderPageResult([older]));
      await c.load();
      expect(c.byId('order')!.updatedAt, newer.updatedAt);
    });

    test('a failed tracking read keeps the last snapshot', () async {
      final repo = _QueuedOrders();
      final c = OrderController(repo);
      await c.refreshTracking('order');
      repo.failTracking = true;
      await c.refreshTracking('order');
      expect(c.tracking['order']?.courierFirstName, 'Awa');
      expect(c.tracking['order']?.late, isTrue);
      expect(c.trackingErrors['order'], isNotNull);
    });
  });

  group('history search', () {
    CustomerOrder past(String id, String dish, String status, DateTime at) =>
        CustomerOrder(
          id: id,
          userId: 'synthetic',
          items: [
            OrderItem(
              id: 'i$id',
              productName: dish,
              imageAsset: '',
              details: '',
              unitPrice: 1000,
              quantity: 1,
            ),
          ],
          address: order().address,
          subtotal: 1000,
          deliveryFee: 0,
          serviceFee: 0,
          paymentMethodLabel: 'SasPay',
          orderStatus: OrderStatus.confirmed,
          paymentStatus: PaymentStatus.paid,
          productionStatus: ProductionStatus.handedOff,
          deliveryStatus: DeliveryStatus.delivered,
          customerStatus: status,
          createdAt: at,
          updatedAt: at,
        );
    final orders = [
      past('abc12345xyz', 'Crème brûlée', 'delivered', DateTime(2026, 11, 2)),
      past(
        'def67890xyz',
        'Attiéké poisson',
        'cancelled',
        DateTime(2026, 11, 20),
      ),
      past('ghi11111xyz', 'Riz gras', 'delivery_failed', DateTime(2026, 12, 1)),
    ];
    List<String> ids(List<CustomerOrder> o) => [for (final x in o) x.id];

    test('matches dish names without accents or case, words in any order', () {
      expect(ids(filterHistory(orders, query: 'CREME')), ['abc12345xyz']);
      expect(ids(filterHistory(orders, query: 'poisson attieke')), [
        'def67890xyz',
      ]);
      expect(filterHistory(orders, query: 'pizza'), isEmpty);
      expect(filterHistory(orders, query: '  '), hasLength(3));
    });

    test('matches the order number and the date shown on the card', () {
      expect(ids(filterHistory(orders, query: 'ghi1')), ['ghi11111xyz']);
      expect(ids(filterHistory(orders, query: '20/11')), ['def67890xyz']);
    });

    test('filters delivered from never-delivered orders', () {
      expect(ids(filterHistory(orders, filter: HistoryFilter.delivered)), [
        'abc12345xyz',
      ]);
      expect(ids(filterHistory(orders, filter: HistoryFilter.notDelivered)), [
        'def67890xyz',
        'ghi11111xyz',
      ]);
      expect(
        filterHistory(orders, query: 'riz', filter: HistoryFilter.delivered),
        isEmpty,
      );
    });
  });

  group('courier marker', () {
    const start = LatLng(5.3600, -4.0083);
    test('heading comes from two real fixes far enough apart', () {
      // ~110 m east, then ~110 m north.
      expect(
        courierBearing(start, const LatLng(5.3600, -4.0073)),
        closeTo(90, 1),
      );
      expect(
        courierBearing(start, const LatLng(5.3610, -4.0083)),
        closeTo(0, 1),
      );
      expect(
        courierBearing(start, const LatLng(5.3600, -4.0093)),
        closeTo(270, 1),
      );
      // ~5 m: GPS noise, no direction.
      expect(courierBearing(start, const LatLng(5.36004, -4.0083)), isNull);
    });

    test('the map says how old the courier position is', () {
      final now = DateTime(2026, 12, 4, 12);
      String age(int s) =>
          courierFixAge(now.subtract(Duration(seconds: s)), now);
      expect(age(5), 'Position du livreur relevée à l’instant');
      expect(age(42), 'Position du livreur relevée il y a 42 s');
      expect(age(185), 'Position du livreur relevée il y a 3 min');
    });
  });

  test('tracking reads the forecast and the real delivery time', () async {
    final api = HttpApiClient(
      baseUrl: 'https://fixture.test/api/v1',
      client: MockClient(
        (request) async => http.Response(
          jsonEncode({
            'data': {
              'deliveryStatus': 'DELIVERED',
              'customerStatus': 'delivered',
              'estimate': {
                'readyAt': '2026-12-04T12:20:00.000Z',
                'readyAtEstimated': true,
                'deliveryAt': '2026-12-04T12:35:00.000Z',
              },
              'delivery': {'deliveredAt': '2026-12-04T12:41:00.000Z'},
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    )..accessToken = 'synthetic';
    final snapshot = await HttpOrderRepository(api).fetchTracking('order');
    expect(snapshot.estimatedReadyAt, DateTime.utc(2026, 12, 4, 12, 20));
    expect(snapshot.estimatedDeliveryAt, DateTime.utc(2026, 12, 4, 12, 35));
    expect(snapshot.readyAtEstimated, isTrue);
    expect(snapshot.deliveredAt, DateTime.utc(2026, 12, 4, 12, 41));
  });
}
