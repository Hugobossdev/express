import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';

class PrivacyController extends ChangeNotifier {
  PrivacyController(this._auth);
  final AuthRepository _auth;
  bool busy = false;
  String? error;
  String? exportJson;
  String? deletionTicketId;
  bool _disposed = false;

  Future<void> export() => _run(() async {
    exportJson = null;
    exportJson = const JsonEncoder.withIndent('  ')
        .convert(await _auth.exportAccountData());
  });

  Future<void> requestDeletion() => _run(() async {
    deletionTicketId = await _auth.requestAccountDeletion();
  });

  Future<void> _run(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      // Refus métier : le serveur dit quoi faire (commande en cours).
      error =
          e is ApiException && e.code == 'ACCOUNT_DELETION_ORDER_IN_PROGRESS'
          ? e.message
          : 'L’opération n’a pas abouti. Vérifie ta connexion et réessaie.';
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
