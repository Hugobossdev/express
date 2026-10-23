import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/state/order_realtime.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/repositories/mock_repositories.dart';

class Socket implements OrderSocket {
  final handlers = <String, void Function(dynamic)>{};
  void Function(dynamic)? ack;
  String? order;
  bool closed = false;
  int connects = 0;
  @override
  void on(String event, void Function(dynamic) callback) =>
      handlers[event] = callback;
  @override
  void subscribe(String orderId, void Function(dynamic) callback) {
    order = orderId;
    ack = callback;
  }

  @override
  void connect() => connects++;
  @override
  void dispose() {
    closed = true;
  }

  void emit(String event, [dynamic data]) => handlers[event]?.call(data);
}

void main() {
  testWidgets(
    'subscription acknowledgement reloads; events filter, deduplicate and batch',
    (tester) async {
      final socket = Socket();
      var refreshes = 0;
      final live = OrderRealtime(
        endpoint: Uri.parse('https://api.test/api/v1'),
        orderId: 'A',
        token: () => 'token',
        onInvalidate: () => refreshes++,
        open: (_, _) => socket,
      );
      live.configure(enabled: true);
      socket.emit('state.changed', {'orderId': 'A', 'eventId': 'before-ack'});
      socket.emit('connect');
      expect(socket.order, 'A');
      socket.ack!({'ok': true});
      expect(refreshes, 1);
      socket.emit('state.changed', {'orderId': 'B', 'eventId': 'wrong'});
      socket.emit('state.changed', {'orderId': 'A', 'eventId': 'event-1'});
      socket.emit('state.changed', {'orderId': 'A', 'eventId': 'event-1'});
      socket.emit('state.changed', {'orderId': 'A', 'eventId': 'event-2'});
      await tester.pump(const Duration(milliseconds: 151));
      expect(refreshes, 2);
      live.dispose();
    },
  );
  testWidgets('reconnect resubscribes and rereads even without an event', (
    tester,
  ) async {
    final sockets = <Socket>[];
    var refreshes = 0;
    final live = OrderRealtime(
      endpoint: Uri.parse('https://api.test'),
      orderId: 'A',
      token: () => 'token',
      onInvalidate: () => refreshes++,
      open: (_, _) {
        final s = Socket();
        sockets.add(s);
        return s;
      },
    );
    live.configure(enabled: true);
    sockets.first.emit('connect');
    sockets.first.ack!({'ok': true});
    sockets.first.emit('disconnect');
    expect(sockets.first.closed, true);
    await tester.pump(const Duration(seconds: 2));
    expect(sockets.length, 2);
    sockets.last.emit('connect');
    sockets.last.ack!({'ok': true});
    expect(refreshes, 2);
    live.dispose();
  });
  testWidgets(
    'pause and token rotation reject old events and acknowledgements',
    (tester) async {
      final sockets = <Socket>[];
      var refreshes = 0;
      String? token = 'A';
      final live = OrderRealtime(
        endpoint: Uri.parse('https://api.test'),
        orderId: 'order',
        token: () => token,
        onInvalidate: () => refreshes++,
        open: (_, value) {
          expect(value, token);
          final s = Socket();
          sockets.add(s);
          return s;
        },
      );
      live.configure(enabled: true);
      sockets.first.emit('connect');
      live.configure(enabled: false);
      sockets.first.ack!({'ok': true});
      await tester.pump(const Duration(seconds: 30));
      expect(refreshes, 0);
      expect(sockets.length, 1);
      token = 'B';
      live.configure(enabled: true);
      sockets.last.emit('connect');
      sockets.last.ack!({'ok': true});
      token = 'rotated';
      live.configure(enabled: true);
      expect(sockets[1].closed, true);
      sockets[1].emit('state.changed', {'orderId': 'order', 'eventId': 'late'});
      await tester.pump(const Duration(milliseconds: 151));
      expect(refreshes, 1);
      live.dispose();
    },
  );
  testWidgets('missing ack times out and refusal never applies an event', (
    tester,
  ) async {
    final sockets = <Socket>[];
    var refreshes = 0;
    final live = OrderRealtime(
      endpoint: Uri.parse('https://api.test'),
      orderId: 'A',
      token: () => 'token',
      onInvalidate: () => refreshes++,
      open: (_, _) {
        final s = Socket();
        sockets.add(s);
        return s;
      },
    );
    live.configure(enabled: true);
    sockets.first.emit('connect');
    await tester.pump(const Duration(seconds: 10));
    expect(sockets.first.closed, true);
    await tester.pump(const Duration(seconds: 2));
    sockets.last.emit('connect');
    sockets.last.ack!({'ok': false});
    sockets.last.emit('state.changed', {
      'orderId': 'A',
      'eventId': 'forbidden',
    });
    expect(refreshes, 0);
    live.dispose();
  });
  testWidgets(
    'account reset closes sockets and prevents reactivation of old watcher',
    (tester) async {
      final socket = Socket();
      var refreshes = 0;
      final orders = OrderController(
        MockOrderRepository(),
        realtimeFactory: (id, callback, current) => OrderRealtime(
          endpoint: Uri.parse('https://api.test'),
          orderId: id,
          token: () => current() ? 'A' : null,
          onInvalidate: callback,
          open: (_, _) => socket,
        ),
      );
      final live = orders.watchOrder('A', () => refreshes++)!;
      live.configure(enabled: true);
      socket.emit('connect');
      orders.resetAccount();
      socket.ack!({'ok': true});
      live.configure(enabled: true);
      expect(socket.closed, true);
      expect(socket.connects, 1);
      expect(refreshes, 0);
      orders.dispose();
    },
  );
}
