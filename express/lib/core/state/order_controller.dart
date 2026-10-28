import 'package:flutter/foundation.dart';

import '../config/app_environment.dart';
import '../models/order_models.dart';
import '../repositories/mock_repositories.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';

class OrderController extends ChangeNotifier {
  OrderController(this._repo);
  final OrderRepository _repo;

  LoadState state = LoadState.idle;
  String? error;
  List<DemoOrder> orders = [];
  final Map<String, TrackingSnapshot> tracking = {};
  final Set<String> _busyOrders = {};
  bool actionInProgress(String id) => _busyOrders.contains(id);

  Future<T> _action<T>(String id, Future<T> Function() operation) async {
    if (!_busyOrders.add(id)) throw StateError('Une action est déjà en cours.');
    notifyListeners();
    try {
      return await operation();
    } finally {
      _busyOrders.remove(id);
      notifyListeners();
    }
  }

  Future<Uri> resumePayment(String id) =>
      _action(id, () => _repo.resumePayment(id));

  Future<void> cancelOrder(String id, String reason) => _action(id, () async {
    final cancelled = await _repo.cancelOrder(id, reason);
    orders = [
      for (final order in orders)
        if (order.id == id)
          order.copyWith(
            paymentStatus: cancelled.paymentStatus,
            productionStatus: cancelled.productionStatus,
            deliveryStatus: cancelled.deliveryStatus,
          )
        else
          order,
    ];
    tracking.remove(id);
  });

  List<DemoOrder> get active => orders.where((o) => !o.isTerminated).toList();
  List<DemoOrder> get past => orders.where((o) => o.isTerminated).toList();

  DemoOrder? byId(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  Future<void> load() async {
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      orders = await _repo.fetchOrders();
      state = LoadState.ready;
    } catch (e) {
      error = e.toString();
      state = LoadState.error;
      debugPrint('OrderController.load failed: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<DemoOrder> create({
    required List<OrderItem> items,
    required Address address,
    required int subtotal,
    required int deliveryFee,
    required int serviceFee,
    required int discount,
    required String paymentMethodLabel,
    String? quoteId,
    String? slot,
  }) async {
    final now = DateTime.now();
    final order = DemoOrder(
      id: MockOrderRepository.newDemoId(),
      userId: 'user_demo',
      items: items,
      address: address,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      serviceFee: serviceFee,
      discount: discount,
      paymentMethodLabel: paymentMethodLabel,
      paymentStatus: AppEnvironment.useDemoData
          ? PaymentStatus.paid
          : PaymentStatus.pending,
      productionStatus: ProductionStatus.queued,
      deliveryStatus: DeliveryStatus.waiting,
      slot: slot,
      createdAt: now,
      updatedAt: now,
    );
    final created = await _repo.createOrder(order, quoteId: quoteId);
    await load();
    return created;
  }

  Future<void> advance(String orderId) async {
    await _repo.advance(orderId);
    orders = await _repo.fetchOrders();
    notifyListeners();
  }

  Future<void> refreshOrder(String orderId) async {
    final refreshed = await _repo.fetchOrder(orderId);
    if (refreshed == null) return;
    final index = orders.indexWhere((order) => order.id == orderId);
    if (index == -1) {
      orders = [...orders, refreshed];
    } else {
      orders[index] = refreshed;
    }
    state = LoadState.ready;
    error = null;
    notifyListeners();
  }

  Future<void> refreshTracking(String orderId) async {
    try {
      tracking[orderId] = await _repo.fetchTracking(orderId);
      notifyListeners();
    } catch (e) {
      tracking.remove(orderId);
      notifyListeners();
      debugPrint('OrderController.refreshTracking failed: $e');
    }
  }
}
