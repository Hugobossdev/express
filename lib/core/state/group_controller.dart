import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/cart_models.dart';
import '../models/group_order.dart';
import '../realtime/order_realtime.dart';
import '../repositories/groups_repository.dart';
import '../repositories/http_api_client.dart';
import '../validation/user_error_message.dart';

typedef GroupRealtimeFactory = OrderRealtime Function(
  void Function() onChanged,
  void Function(bool) onConnection,
);

/// Un groupe ouvert à l'écran. Le serveur décide de tout ; ici on garde le dernier état reçu,
/// sans jamais le remplacer par un plus ancien.
class GroupController extends ChangeNotifier {
  GroupController(
    this._repository,
    this.id, {
    GroupRealtimeFactory? realtime,
    this.pollEvery = const Duration(seconds: 30),
  }) : _session = _repository.session {
    _realtime = realtime?.call(
      () => unawaited(refresh()),
      (live) => _live = live,
    );
  }

  final GroupsRepository _repository;
  final String id;
  final Duration pollEvery;
  final int _session;
  OrderRealtime? _realtime;
  bool _live = false, _disposed = false;
  Timer? _timer;

  GroupOrder? group;
  String? error;

  /// La personne n'est plus dans ce groupe, ou il n'existe plus.
  bool lost = false;
  bool busy = false;
  bool get loading => group == null && error == null && !lost;

  /// Ordre de départ des demandes : départage deux réponses de même version.
  int _clock = 0, _shown = 0;
  Future<void>? _reading;
  bool _again = false;

  bool get _current => !_disposed && _repository.session == _session;

  Future<void> refresh() {
    final running = _reading;
    if (running != null) {
      _again = true;
      return running;
    }
    return _reading = _read().whenComplete(() {
      _reading = null;
      if (!_again) return;
      _again = false;
      if (_current) unawaited(refresh());
    });
  }

  Future<void> _read() async {
    final order = ++_clock;
    try {
      final next = await _repository.detail(id);
      _show(next, order);
    } catch (failure) {
      if (!_current) return;
      if (failure is ApiException && failure.statusCode == 404) {
        group = null;
        error = null;
        lost = true;
        setVisible(false);
      } else {
        error = userErrorMessage(failure);
      }
      notifyListeners();
    }
    if (_current && _timer != null) _realtime?.syncToken();
  }

  void _show(GroupOrder next, int order) {
    if (!_current) return;
    final shown = group;
    if (shown != null &&
        (next.version < shown.version ||
            next.version == shown.version && order < _shown)) {
      return;
    }
    group = next;
    _shown = order;
    error = null;
    notifyListeners();
  }

  /// À l'écran : temps réel, ou une relecture régulière tant qu'il manque.
  void setVisible(bool visible) {
    _timer?.cancel();
    _timer = null;
    if (visible && !lost) {
      _timer = Timer.periodic(pollEvery, (_) {
        if (!_live || _due) unawaited(refresh());
      });
      unawaited(refresh());
    }
    _realtime?.pause(_timer == null);
  }

  /// Une heure vient de passer : le serveur ne prévient pas, mais l'état change.
  bool get _due {
    final now = DateTime.now();
    return switch (group?.status) {
      null => true,
      GroupStatus.open => now.isAfter(group!.expiresAt),
      GroupStatus.addsClosed ||
      GroupStatus.locked => now.isAfter(group!.closesAt),
      _ => false,
    };
  }

  /// Une écriture à la fois. Après un refus ou un doute, l'état du serveur est relu ;
  /// l'erreur remonte à l'écran, qui l'explique.
  Future<void> _write(Future<GroupOrder?> Function() send) async {
    if (busy) throw StateError('Une modification est déjà en cours.');
    busy = true;
    notifyListeners();
    final order = ++_clock;
    try {
      final next = await send();
      if (next != null) _show(next, order);
    } catch (_) {
      if (_current) unawaited(refresh());
      rethrow;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> add(CartItem item) =>
      _write(() => _repository.addLine(id, item));
  Future<void> update(GroupLine line, CartItem item) =>
      _write(() => _repository.updateLine(id, line, item));
  Future<void> remove(GroupLine line) =>
      _write(() => _repository.deleteLine(id, line));
  Future<void> setDone(bool done) =>
      _write(() => _repository.updateMe(id, done: done));
  Future<void> rename(String name) =>
      _write(() => _repository.updateMe(id, name: name));
  Future<void> leave() => _write(() async {
    await _repository.leave(id);
    return null;
  });
  Future<void> removeMember(String memberId) =>
      _write(() => _repository.removeMember(id, memberId));
  Future<void> edit({
    String? name,
    int? expiresInMinutes,
    GroupSlot? slot,
    String? addressId,
  }) => _write(
    () => _repository.edit(
      id,
      name: name,
      expiresInMinutes: expiresInMinutes,
      slot: slot,
      addressId: addressId,
    ),
  );
  Future<void> replaceCode() => _write(() => _repository.replaceCode(id));
  Future<void> lock({GroupSlot? slot, String? couponCode}) =>
      _write(() => _repository.lock(id, slot: slot, couponCode: couponCode));
  Future<void> reopen({int? expiresInMinutes, GroupSlot? slot}) => _write(
    () =>
        _repository.reopen(id, expiresInMinutes: expiresInMinutes, slot: slot),
  );
  Future<void> cancel() => _write(() => _repository.cancel(id));

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _realtime?.dispose();
    super.dispose();
  }
}
