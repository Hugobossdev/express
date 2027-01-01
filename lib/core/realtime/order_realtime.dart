import 'package:socket_io_client/socket_io_client.dart' as io;

import '../repositories/http_api_client.dart';

/// Events invalidate the view; REST remains the authority for statuses and GPS.
/// `.group` follows a shared group instead of an order: the server already
/// addresses its members personally, so there is nothing to subscribe to.
class OrderRealtime {
  OrderRealtime(
    this.api,
    this.orderId, {
    required this.onChanged,
    required this.onConnection,
    this.socketFactory = io.io,
  }) : _key = 'orderId';
  OrderRealtime.group(
    this.api,
    this.orderId, {
    required this.onChanged,
    required this.onConnection,
    this.socketFactory = io.io,
  }) : _key = 'groupId';
  final String _key;
  final io.Socket Function(String, Map<String, dynamic>) socketFactory;
  final HttpApiClient api;
  final String orderId;
  final void Function() onChanged;
  final void Function(bool) onConnection;
  io.Socket? _socket;
  String? _token;
  bool _paused = false, _disposed = false;

  void syncToken() {
    if (_disposed || _paused) return;
    final token = api.accessToken;
    if (token == null) {
      _close();
      return;
    }
    if (_socket != null && _token == token) {
      if (!_socket!.connected) _socket!.connect();
      return;
    }
    _close();
    _token = token;
    final socket = socketFactory(
      api.realtimeOrigin,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableForceNew()
          .setAuth({'token': token})
          .build(),
    );
    _socket = socket;
    bool current() => !_disposed && !_paused && identical(_socket, socket);
    socket.onConnect((_) {
      if (!current()) return;
      if (_key == 'groupId') {
        onConnection(true);
        onChanged();
        return;
      }
      socket.emitWithAck(
        'subscribe',
        {'orderId': orderId},
        ack: (value) {
          if (!current()) return;
          final authorized = value is Map && value['ok'] == true;
          onConnection(authorized);
          if (authorized) {
            onChanged(); // recover all updates missed while disconnected
          }
        },
      );
    });
    socket.on('state.changed', (value) {
      if (current() && value is Map && value[_key] == orderId) onChanged();
    });
    socket.onDisconnect((_) {
      if (current()) onConnection(false);
    });
    socket.onConnectError((_) {
      if (current()) onConnection(false);
    });
    socket.connect();
  }

  void pause(bool value) {
    _paused = value;
    if (value) {
      _close();
    } else {
      syncToken();
    }
  }

  void _close() {
    final socket = _socket;
    _socket = null;
    _token = null;
    socket?.dispose();
    if (!_disposed) onConnection(false);
  }

  void dispose() {
    _disposed = true;
    _close();
  }
}
