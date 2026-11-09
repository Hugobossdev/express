import 'package:flutter_test/flutter_test.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:miadounou/core/realtime/order_realtime.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

class TestSocket implements io.Socket {
  final handlers = <String, Function>{};
  bool closed = false;
  @override
  bool connected = false;
  Function? acknowledgement;
  dynamic subscription;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
  @override
  Function() on(String event, Function(dynamic) handler) {
    handlers[event] = handler;
    return () => handlers.remove(event);
  }

  @override
  io.Socket connect() {
    connected = true;
    handlers['connect']?.call(null);
    return this;
  }

  @override
  void emitWithAck(
    String event,
    dynamic data, {
    Function? ack,
    bool binary = false,
  }) {
    expect(event, 'subscribe');
    subscription = data;
    acknowledgement = ack;
  }

  @override
  void dispose() {
    closed = true;
    connected = false;
  }
}

void main() {
  test('Tracking reconnects with fresh credentials and ignores stale sockets and other orders', () {
    final api = HttpApiClient(baseUrl: 'https://api.example.test/api/v1')
      ..accessToken = 'first';
    final sockets = <TestSocket>[];
    var changes = 0;
    var live = false;
    final realtime = OrderRealtime(
      api,
      'order-1',
      onChanged: () => changes++,
      onConnection: (v) => live = v,
      socketFactory: (url, options) {
        expect(url, 'https://api.example.test');
        expect(options['auth'], {'token': api.accessToken});
        final socket = TestSocket();
        sockets.add(socket);
        return socket;
      },
    );
    realtime.syncToken();
    final first = sockets.single;
    expect(first.subscription, {'orderId': 'order-1'});
    first.acknowledgement!({'ok': true});
    expect(live, isTrue);
    expect(changes, 1);
    first.handlers['state.changed']!({'orderId': 'another'});
    expect(changes, 1);
    first.handlers['state.changed']!({'orderId': 'order-1'});
    expect(changes, 2);
    api.accessToken = 'rotated';
    realtime.syncToken();
    expect(first.closed, isTrue);
    expect(sockets.length, 2);
    first.handlers['state.changed']!({'orderId': 'order-1'});
    expect(changes, 2);
    realtime.pause(true);
    expect(sockets.last.closed, isTrue);
    expect(live, isFalse);
    realtime.pause(false);
    expect(sockets.length, 3);
    sockets.last.acknowledgement!({'ok': false});
    expect(live, isFalse);
    realtime.dispose();
    sockets.last.handlers['state.changed']!({'orderId': 'order-1'});
    expect(changes, 2);
  });
}
