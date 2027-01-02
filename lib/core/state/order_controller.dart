import 'package:flutter/foundation.dart';

import '../models/order_models.dart';
import '../repositories/http_api_client.dart';
import '../repositories/repositories.dart';
import 'catalog_controller.dart';
import '../validation/user_error_message.dart';

class OrderController extends ChangeNotifier {
  bool _disposed = false;
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  OrderController(this._repo);
  final OrderRepository _repo;
  OrderCreationAttempt? get creationAttempt => _repo.creationAttempt;

  LoadState state = LoadState.idle;
  String? error;
  final Map<String, DateTime> lastSuccessfulRead = {};
  final Map<String, String> refreshErrors = {};
  DateTime? listLastSuccessfulRead;
  bool get listStale =>
      listLastSuccessfulRead != null && state == LoadState.error;
  final Map<String, DateTime> trackingLastSuccessfulRead = {};
  final Map<String, String> trackingErrors = {};
  bool stale(String id) => refreshErrors.containsKey(id);
  List<CustomerOrder> orders = [];
  String? nextCursor;
  bool loadingMore = false;
  int _loadGeneration = 0;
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

  Future<void> cancelOrder(String id, String reason) => _action(id, () async {
    final cancelled = await _repo.cancelOrder(id, reason);
    orders = [
      for (final order in orders)
        if (order.id == id) cancelled else order,
    ];
    tracking.remove(id);
  });

  List<CustomerOrder> get active =>
      orders.where((o) => !o.isTerminated).toList();
  List<CustomerOrder> get past => orders.where((o) => o.isTerminated).toList();

  /// A response that left the server before the one already shown (slow list
  /// read racing a refresh) must not roll the order back to an older state.
  CustomerOrder _newest(CustomerOrder incoming) {
    final current = byId(incoming.id);
    if (current == null) return incoming;
    // La liste ne porte pas les notes par plat : elle n'efface pas celles du détail.
    final losesReviews =
        current.items.any((i) => i.reviewable != null) &&
        !incoming.items.any((i) => i.reviewable != null);
    return incoming.updatedAt.isBefore(current.updatedAt) ||
            losesReviews &&
                incoming.updatedAt.isAtSameMomentAs(current.updatedAt)
        ? current
        : incoming;
  }

  CustomerOrder? byId(String id) {
    for (final o in orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    state = LoadState.loading;
    error = null;
    notifyListeners();
    try {
      final page = await _repo.fetchPage();
      if (_disposed || generation != _loadGeneration) return;
      orders = [for (final order in page.items) _newest(order)];
      nextCursor = page.nextCursor;
      listLastSuccessfulRead = DateTime.now();
      for (final order in page.items) {
        lastSuccessfulRead[order.id] = listLastSuccessfulRead!;
        refreshErrors.remove(order.id);
      }
      state = LoadState.ready;
    } catch (e) {
      if (_disposed || generation != _loadGeneration) return;
      error = userErrorMessage(e);
      state = LoadState.error;
      debugPrint('OrderController.load failed: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    final cursor = nextCursor;
    if (cursor == null || loadingMore) return;
    final generation = _loadGeneration;
    loadingMore = true;
    error = null;
    notifyListeners();
    try {
      final page = await _repo.fetchPage(before: cursor);
      if (_disposed || generation != _loadGeneration) return;
      final ids = orders.map((o) => o.id).toSet();
      orders = [...orders, ...page.items.where((o) => ids.add(o.id))];
      nextCursor = page.nextCursor;
    } catch (_) {
      if (!_disposed && generation == _loadGeneration) {
        error = 'Impossible de charger la suite. Réessaie.';
      }
    } finally {
      loadingMore = false;
      notifyListeners();
    }
  }

  Future<CustomerOrder> create({
    required List<OrderItem> items,
    required Address address,
    required int subtotal,
    required int deliveryFee,
    required int serviceFee,
    required int discount,
    required String paymentMethodLabel,
    String? quoteId,
    String? instructions,
    String? slot,
  }) async {
    final now = DateTime.now();
    final order = CustomerOrder(
      id: HttpApiClient.newIdempotencyKey(),
      userId: '',
      items: items,
      address: address,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      serviceFee: serviceFee,
      discount: discount,
      paymentMethodLabel: paymentMethodLabel,
      paymentStatus: PaymentStatus.pending,
      productionStatus: ProductionStatus.queued,
      deliveryStatus: DeliveryStatus.waiting,
      slot: slot,
      createdAt: now,
      updatedAt: now,
    );
    try {
      final created = await _repo.createOrder(
        order,
        quoteId: quoteId,
        instructions: instructions,
      );
      await load();
      return created;
    } finally {
      // Cart and checkout must expose recovery after a lost creation response.
      notifyListeners();
    }
  }

  Future<void> refreshOrder(String orderId) async {
    try {
      final refreshed = await _repo.fetchOrder(orderId);
      if (_disposed) return;
      if (refreshed == null) {
        orders.removeWhere((o) => o.id == orderId);
        refreshErrors[orderId] = 'Commande introuvable ou inaccessible.';
      } else {
        final index = orders.indexWhere((order) => order.id == orderId);
        if (index == -1) {
          orders = [...orders, refreshed];
        } else {
          orders[index] = _newest(refreshed);
        }
        lastSuccessfulRead[orderId] = DateTime.now();
        refreshErrors.remove(orderId);
        state = LoadState.ready;
        error = null;
      }
    } catch (_) {
      if (!_disposed) refreshErrors[orderId] = 'Actualisation impossible. Les derniers états reçus sont conservés.';
      rethrow;
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> refreshTracking(String orderId) async {
    try {
      final snapshot = await _repo.fetchTracking(orderId);
      if (_disposed) return;
      tracking[orderId] = snapshot;
      trackingLastSuccessfulRead[orderId] = DateTime.now();
      trackingErrors.remove(orderId);
      notifyListeners();
    } catch (e) {
      if (_disposed) return;
      // Keep the last snapshot (courier, timeline, delay): the page dates it
      // and the map drops positions older than 5 minutes on its own.
      trackingErrors[orderId] =
          'Les dernières informations reçues restent affichées.';
      notifyListeners();
      debugPrint('OrderController.refreshTracking failed: $e');
    }
  }
}
