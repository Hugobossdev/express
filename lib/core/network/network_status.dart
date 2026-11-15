import 'package:flutter/foundation.dart';

/// Reachability of the Core API as observed by real requests.
///
/// No extra plugin: every HTTP client reports its outcome here. A network
/// failure (timeout, socket/client error) marks the API unreachable; the next
/// response, whatever its status code, marks it reachable again.
class NetworkStatus extends ChangeNotifier {
  NetworkStatus._();
  static final NetworkStatus instance = NetworkStatus._();

  bool _unreachable = false;
  DateTime? _since;

  /// True after the last request failed before reaching the server.
  bool get unreachable => _unreachable;

  /// When the current outage was first observed.
  DateTime? get since => _since;

  void markUnreachable() {
    if (_unreachable) return;
    _unreachable = true;
    _since = DateTime.now();
    notifyListeners();
  }

  void markReachable() {
    if (!_unreachable) return;
    _unreachable = false;
    _since = null;
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    _unreachable = false;
    _since = null;
  }
}
