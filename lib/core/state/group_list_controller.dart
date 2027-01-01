import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/group_order.dart';
import '../repositories/groups_repository.dart';
import '../validation/user_error_message.dart';

/// Les groupes de la personne connectée, pour le panier et le compte.
class GroupListController extends ChangeNotifier {
  GroupListController(this._repository) {
    unawaited(load());
  }
  final GroupsRepository _repository;

  /// `null` : pas encore lus.
  List<GroupSummary>? items;
  bool enabled = false, _disposed = false;
  String? error, _cursor;
  Future<void>? _loading;

  bool get hasMore => _cursor != null;
  List<GroupSummary> get ongoing => [
    for (final group in items ?? const <GroupSummary>[])
      if (group.status.ongoing) group,
  ];

  /// Jamais lus à cause d'une panne : le dire, un groupe attend peut-être.
  bool get unread => items == null && error != null;

  /// Option fermée et aucun groupe : rien à proposer.
  bool get visible => enabled || unread || (items?.isNotEmpty ?? false);

  Future<void> load() => _read(null);
  Future<void> more() => _read(_cursor);

  Future<void> _read(String? cursor) =>
      _loading ??= _fetch(cursor).whenComplete(() => _loading = null);

  Future<void> _fetch(String? cursor) async {
    if (!_repository.signedIn) return;
    try {
      final page = await _repository.list(cursor: cursor);
      if (_disposed) return;
      items = [if (cursor != null) ...?items, ...page.items];
      enabled = page.enabled;
      _cursor = page.nextCursor;
      error = null;
    } catch (failure) {
      if (_disposed) return;
      error = userErrorMessage(failure);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
