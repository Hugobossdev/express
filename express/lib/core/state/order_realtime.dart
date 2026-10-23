import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

abstract class OrderSocket {
  void on(String event, void Function(dynamic) callback);
  void subscribe(String orderId, void Function(dynamic) ack);
  void connect();
  void dispose();
}

class SocketIoOrderSocket implements OrderSocket {
  SocketIoOrderSocket(Uri endpoint, String token)
    : _socket = io.io(endpoint.origin, {
        'transports': ['websocket'],
        'path': '/socket.io/',
        'autoConnect': false,
        'reconnection': false,
        'forceNew': true,
        'multiplex': false,
        'timeout': 10000,
        'auth': {'token': token},
      });
  final io.Socket _socket;
  @override
  void on(String event, void Function(dynamic) callback) =>
      _socket.on(event, callback);
  @override
  void subscribe(String orderId, void Function(dynamic) ack) =>
      _socket.emitWithAck('subscribe', {'orderId': orderId}, ack: ack);
  @override
  void connect() => _socket.connect();
  @override
  void dispose() => _socket.dispose();
}

/// Socket messages only invalidate the existing authorized REST projection.
class OrderRealtime {
  OrderRealtime({
    required this.endpoint,
    required this.orderId,
    required this.token,
    required this.onInvalidate,
    OrderSocket Function(Uri, String)? open,
  }) : _open = open ?? SocketIoOrderSocket.new;
  final Uri endpoint;
  final String orderId;
  final String? Function() token;
  final void Function() onInvalidate;
  final OrderSocket Function(Uri, String) _open;
  OrderSocket? _socket;
  String? _activeToken;
  Timer? _retry, _deadline, _batch;
  final _seen = <String>{};
  int _generation = 0, _failures = 0;
  bool _enabled = false, _disposed = false, _acknowledged = false;

  void configure({required bool enabled}) {
    if (_disposed) return;
    _enabled = enabled;
    final current = enabled ? token() : null;
    if (current == null) {
      _stop();
      return;
    }
    if (current == _activeToken && (_socket != null || _retry != null)) return;
    _stop();
    _activeToken = current;
    _failures = 0;
    _connect();
  }

  void _connect() {
    if (_disposed || !_enabled || token() == null) return;
    final current = token()!;
    _activeToken = current;
    final generation = ++_generation;
    bool valid() =>
        !_disposed &&
        _enabled &&
        generation == _generation &&
        token() == current;
    try {
      final socket = _open(endpoint, current);
      _socket = socket;
      _deadline = Timer(const Duration(seconds: 10), () => _lost(generation));
      socket.on('connect', (_) {
        if (!valid()) return;
        socket.subscribe(orderId, (reply) {
          if (!valid()) return;
          if (reply is! Map || reply['ok'] != true) {
            _lost(generation);
            return;
          }
          _deadline?.cancel();
          _acknowledged = true;
          _failures = 0;
          onInvalidate();
        });
      });
      socket.on('state.changed', (data) {
        if (!valid() ||
            !_acknowledged ||
            data is! Map ||
            data['orderId'] != orderId) {
          return;
        }
        final eventId = data['eventId'];
        if (eventId is! String ||
            eventId.isEmpty ||
            eventId.length > 128 ||
            !_seen.add(eventId)) {
          return;
        }
        if (_seen.length > 256) _seen.remove(_seen.first);
        _batch ??= Timer(const Duration(milliseconds: 150), () {
          _batch = null;
          if (valid()) onInvalidate();
        });
      });
      for (final event in ['disconnect', 'connect_error', 'error']) {
        socket.on(event, (_) => _lost(generation));
      }
      socket.connect();
    } catch (_) {
      _lost(generation);
    }
  }

  void _lost(int generation) {
    if (_disposed || generation != _generation) return;
    _stop();
    if (!_enabled || token() == null) return;
    _activeToken = token();
    final seconds = [2, 4, 8, 16, 30][_failures.clamp(0, 4)];
    _failures++;
    _retry = Timer(Duration(seconds: seconds), () {
      _retry = null;
      _connect();
    });
  }

  void _stop() {
    _generation++;
    _retry?.cancel();
    _retry = null;
    _deadline?.cancel();
    _deadline = null;
    _batch?.cancel();
    _batch = null;
    _acknowledged = false;
    final socket = _socket;
    _socket = null;
    _activeToken = null;
    socket?.dispose();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stop();
    _seen.clear();
  }
}
