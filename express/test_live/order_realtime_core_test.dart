import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/state/order_controller.dart';
import 'package:miadounou/core/state/order_realtime.dart';

Future<void> until(bool Function() ready) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Core realtime convergence timed out');
    }
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
}

void main() {
  test('production Express socket receives Core events and rejects another account', () async {
    final env = Platform.environment;
    final base = env['MIADOUNOU_LIVE_API'];
    expect(base, isNotNull, reason: 'Run test-platform.cjs --express-realtime');
    final endpoint = Uri.parse(base!);
    expect(['localhost', '127.0.0.1'], contains(endpoint.host));
    final id = env['MIADOUNOU_LIVE_ORDER']!;
    final eventAck = File(env['MIADOUNOU_LIVE_EVENT_ACK']!);
    bool published(int index) =>
        eventAck.existsSync() && eventAck.readAsStringSync() == '$index';
    final api = HttpApiClient(baseUrl: base)
      ..accessToken = env['MIADOUNOU_LIVE_ACCESS'];
    final repo = HttpOrderRepository(api);
    final sockets = <SocketIoOrderSocket>[];
    var reads = 0;
    Object? readError;
    final controller = OrderController(
      repo,
      realtimeFactory: (orderId, invalidate, current) => OrderRealtime(
        endpoint: endpoint,
        orderId: orderId,
        token: () => current() ? api.accessToken : null,
        onInvalidate: invalidate,
        open: (uri, token) {
          final socket = SocketIoOrderSocket(uri, token);
          sockets.add(socket);
          return socket;
        },
      ),
    );
    final foreign = SocketIoOrderSocket(
      endpoint,
      env['MIADOUNOU_OTHER_ACCESS']!,
    );
    final invalid = SocketIoOrderSocket(endpoint, 'invalid-test-token');
    try {
      final denied = Completer<dynamic>();
      foreign.on(
        'connect',
        (_) => foreign.subscribe(id, (ack) => denied.complete(ack)),
      );
      foreign.connect();
      expect(
        (await denied.future.timeout(const Duration(seconds: 15)))['ok'],
        false,
      );
      final otherApi = HttpApiClient(baseUrl: base)
        ..accessToken = env['MIADOUNOU_OTHER_ACCESS'];
      expect(await HttpOrderRepository(otherApi).fetchOrder(id), isNull);
      var foreignEvents = 0;
      foreign.on('state.changed', (data) {
        if (data is Map && data['orderId'] == id) foreignEvents++;
      });
      final rejected = Completer<void>();
      invalid.on('connect_error', (_) {
        if (!rejected.isCompleted) rejected.complete();
      });
      invalid.connect();
      await rejected.future.timeout(const Duration(seconds: 15));

      final live = controller.watchOrder(id, () {
        unawaited(() async {
          try {
            await controller.refreshOrder(id);
            await controller.refreshTracking(id);
            reads++;
          } catch (error) {
            readError = error;
          }
        }());
      })!;
      live.configure(enabled: true);
      await until(() => reads == 1 || readError != null);
      expect(readError, isNull);
      expect(controller.byId(id)!.deliveryStatus.name, 'delivered');
      stdout.writeln('QA_PUBLISH_ORDER');
      await until(() => published(1));
      await until(() => reads >= 2 || readError != null);
      expect(readError, isNull);
      expect(foreignEvents, 0);

      await Future<void>.delayed(const Duration(milliseconds: 500));
      final beforeReconnect = reads;
      sockets.last
          .dispose(); // Real transport interruption; coordinator reconnects.
      await until(() => sockets.length >= 2 && reads > beforeReconnect);
      live.configure(enabled: false);
      final paused = reads;
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(reads, paused);
      live.configure(enabled: true);
      await until(() => reads > paused);
      controller.resetAccount();
      final stopped = reads;
      stdout.writeln('QA_PUBLISH_ORDER');
      await until(() => published(2));
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(reads, stopped);
      expect(controller.byId(id), isNull);
      expect(foreignEvents, 0);
    } finally {
      controller.dispose();
      foreign.dispose();
      invalid.dispose();
      for (final socket in sockets) {
        socket.dispose();
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
