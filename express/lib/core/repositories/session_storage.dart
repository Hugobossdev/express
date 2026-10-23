import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

abstract class RefreshTokenStore {
  Future<String?> read();
  Future<void> write(String? token);
}

class SessionPersistenceException implements Exception {
  const SessionPersistenceException();
  @override
  String toString() =>
      'Impossible de confirmer le stockage sécurisé de la session. Réessaie.';
}

/// Non-secret device preferences and account-scoped diet choices.
class SessionPreferencesStore {
  SessionPreferencesStore(String environment)
    : prefix =
          'express.preferences.v1.${base64Url.encode(utf8.encode(environment))}';
  final String prefix;
  Future<void> _tail = Future<void>.value();
  Future<Map<String, dynamic>> read(String scope) async {
    await _tail;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$prefix.$scope');
    if (raw == null) return {};
    try {
      final value = jsonDecode(raw);
      return value is Map<String, dynamic> ? value : {};
    } on FormatException {
      return {};
    }
  }

  Future<void> write(String scope, Map<String, dynamic> value) {
    final encoded = jsonEncode(value);
    final operation = _tail.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString('$prefix.$scope', encoded)) {
        throw StateError('Preferences unavailable');
      }
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  String accountScope(String id) =>
      'account.${base64Url.encode(utf8.encode(id))}';
}
