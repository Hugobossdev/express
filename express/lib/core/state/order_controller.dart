import 'order_realtime.dart';
import 'account_state.dart';

import 'package:flutter/foundation.dart';

import '../config/app_environment.dart';
import '../models/order_models.dart';
import '../repositories/mock_repositories.dart';
import '../repositories/repositories.dart';
import '../repositories/checkout_recovery.dart';
import 'catalog_controller.dart';

class OrderController extends AccountState {
  OrderController(this._repo, {this.realtimeFactory});
  final OrderRealtime Function(String, void Function(), bool Function())?
  realtimeFactory;
  final Set<OrderRealtime> _liveConnections = {};
  OrderRealtime? watchOrder(String id, void Function() onInvalidate) {
    final epoch = accountEpoch;
    final connection = realtimeFactory?.call(
      id,
      onInvalidate,
      () => isCurrentAccount(epoch),
    );
    if (connection != null) _liveConnections.add(connection);
    return connection;
  }

  void unwatchOrder(OrderRealtime? connection) {
    connection?.dispose();
    _liveConnections.remove(connection);
  }

  void _closeLiveConnections() {
    for (final connection in _liveConnections) {
      connection.dispose();
    }
    _liveConnections.clear();
  }

  @override
  void dispose() {
    _closeLiveConnections();
    super.dispose();
  }

  @override
  void resetAccount() {
    invalidateAccount();
    _closeLiveConnections();
    state = LoadState.idle;
    error = null;
    orders = [];
    _listRevision++;
    nextCursor = null;
    loadingMore = false;
    moreError = null;
    _seenCursors.clear();
    tracking.clear();
    _busyOrders.clear();
    notifyListeners();
  }

  final OrderRepository _repo;
  bool get supportsCheckoutRecovery => _repo is CheckoutRecoveryRepository;
  Future<PendingCheckout?> pendingCheckout() async =>
      _repo is CheckoutRecoveryRepository
      ? await (_repo as CheckoutRecoveryRepository).pendingCheckout()
      : null;
  Future<DemoOrder> recoverCheckout() =>
      (_repo as CheckoutRecoveryRepository).recoverCheckout();
  Future<DemoOrder?> resolveCheckout() =>
      (_repo as CheckoutRecoveryRepository).resolveCheckout();
  Future<void> acknowledgeCheckout(String id) async {
    if (_repo is CheckoutRecoveryRepository)
      await (_repo as CheckoutRecoveryRepository).acknowledgeCheckout(id);
  }

  LoadState state = LoadState.idle;
  String? error;
  List<DemoOrder> orders = [];
  int _listRevision = 0;
  String? nextCursor;
  bool loadingMore = false;
  String? moreError;
  final Set<String> _seenCursors = {};
  bool get hasMore => nextCursor != null;

  Future<OrderPage> _fetchPage({String? before}) async =>
      _repo is PaginatedOrderRepository
      ? (_repo as PaginatedOrderRepository).fetchOrderPage(before: before)
      : OrderPage(await _repo.fetchOrders());
  final Map<String, TrackingSnapshot> tracking = {};
  final Set<String> _busyOrders = {};
  bool actionInProgress(String id) => _busyOrders.contains(id);

  Future<T> _action<T>(String id, Future<T> Function() operation) async {
    final epoch = accountEpoch;
    if (!_busyOrders.add(id)) throw StateError('Une action est déjà en cours.');
    notifyListeners();
    try {
      return await operation();
    } finally {
      if (isCurrentAccount(epoch)) {
        _busyOrders.remove(id);
        notifyListeners();
      }
    }
  }

  Future<Uri> resumePayment(String id) =>
      _action(id, () => accountRequest(() => _repo.resumePayment(id)));

  Future<void> cancelOrder(String id, String reason) => _action(id, () async {
    final cancelled = await accountRequest(() => _repo.cancelOrder(id, reason));
    orders = [
      for (final order in orders)
        if (order.id == id)
          order.copyWith(
            status: cancelled.status,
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
    final epoch = accountEpoch;
    final revision = ++_listRevision;
    nextCursor = null;
    moreError = null;
    loadingMore = false;
    _seenCursors.clear();
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final page = await accountRequest(() => _fetchPage());
      if (revision != _listRevision) return;
      orders = page.items;
      nextCursor = page.nextCursor;
      state = LoadState.ready;
    } catch (e) {
      if (e is AccountChanged || revision != _listRevision) return;
      error = e.toString();
      state = LoadState.error;
      debugPrint('OrderController.load failed: $e');
    } finally {
      if (isCurrentAccount(epoch) && revision == _listRevision) {
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (cursor == null || loadingMore || state != LoadState.ready) return;
    final epoch = accountEpoch;
    final revision = _listRevision;
    loadingMore = true;
    moreError = null;
    notifyListeners();
    try {
      final page = await accountRequest(() => _fetchPage(before: cursor));
      if (revision != _listRevision) return;
      if (page.nextCursor == cursor ||
          (page.nextCursor != null && _seenCursors.contains(page.nextCursor))) {
        throw StateError('Pagination incohérente. Actualise les commandes.');
      }
      final ids = orders.map((order) => order.id).toSet();
      orders = [...orders, ...page.items.where((order) => ids.add(order.id))];
      _seenCursors.add(cursor);
      nextCursor = page.nextCursor;
    } catch (e) {
      if (e is AccountChanged || revision != _listRevision) return;
      moreError = 'Impossible de charger la suite. Réessaie ou actualise les commandes.';
    } finally {
      if (isCurrentAccount(epoch) && revision == _listRevision) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> reorder(String orderId) =>
      accountRequest(() => _repo.reorder(orderId));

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
    final epoch = accountEpoch;
    final now = DateTime.now();
    final order = DemoOrder(
      id: MockOrderRepository.newDemoId(),
      status: AppEnvironment.useDemoData
          ? OrderStatus.confirmed
          : OrderStatus.created,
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
    final created = await accountRequest(
      () => _repo.createOrder(order, quoteId: quoteId),
    );
    await load();
    checkAccount(epoch);
    return created;
  }

  Future<void> advance(String orderId) async {
    await accountRequest(() => _repo.advance(orderId));
    await load();
  }

  Future<void> refreshOrder(String orderId) async {
    final refreshed = await accountRequest(() => _repo.fetchOrder(orderId));
    if (refreshed == null) return;
    final index = orders.indexWhere((order) => order.id == orderId);
    if (index == -1) {
      orders = [...orders, refreshed];
    } else {
      orders[index] = refreshed;
    }
    notifyListeners();
  }

  Future<void> refreshTracking(String orderId) async {
    try {
      tracking[orderId] = await accountRequest(
        () => _repo.fetchTracking(orderId),
      );
      notifyListeners();
    } catch (e) {
      if (e is AccountChanged) return;
      tracking.remove(orderId);
      notifyListeners();
      debugPrint('OrderController.refreshTracking failed: $e');
    }
  }
}
