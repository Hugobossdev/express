import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../repositories/http_api_client.dart';

/// Keeps what must survive an app restart: the refresh token (secure storage)
/// and whether onboarding was completed (preferences). The short-lived access
/// token is never stored; it is re-issued from the refresh token at startup.
abstract class SessionPersistence {
  Future<bool> readOnboardingDone();
  Future<void> saveOnboardingDone();

  /// Puts the stored session back into the API client. True when the client
  /// now holds fresh tokens. A rejected token is forgotten; a network failure
  /// keeps it so the next launch can try again.
  Future<bool> restoreTokens();

  /// Takes the restored tokens out of memory for this launch; the stored
  /// session stays for the next one.
  void suspendTokens();
}

class StoredSession implements SessionPersistence {
  StoredSession(this._api, {this._storage = const FlutterSecureStorage()}) {
    _api.onRefreshTokenChanged = _persist;
  }

  static const _refreshKey = 'miadounou.express.refreshToken';
  static const _onboardingKey = 'miadounou.express.onboardingDone';

  final HttpApiClient _api;
  final FlutterSecureStorage _storage;
  Future<void> _writes = Future.value();

  // Writes are chained so a logout can never be overtaken by an older save.
  void _persist(String? token) {
    _writes = _writes.then((_) async {
      try {
        if (token == null) {
          await _storage.delete(key: _refreshKey);
        } else {
          await _storage.write(key: _refreshKey, value: token);
        }
      } catch (error) {
        if (kDebugMode) debugPrint('Session storage unavailable: $error');
      }
    });
  }

  @override
  Future<bool> readOnboardingDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_onboardingKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> saveOnboardingDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_onboardingKey, true);
    } catch (error) {
      if (kDebugMode) debugPrint('Onboarding flag not saved: $error');
    }
  }

  @override
  void suspendTokens() => _api.clearTokens(forgetStored: false);

  @override
  Future<bool> restoreTokens() async {
    String? token;
    try {
      await _writes;
      token = await _storage.read(key: _refreshKey);
    } catch (error) {
      if (kDebugMode) debugPrint('Session storage unreadable: $error');
      return false;
    }
    if (token == null || token.isEmpty) return false;
    // No retry: a request that timed out may still have rotated the token,
    // and resending it is a replay that revokes the whole session.
    try {
      await _api.restoreSession(token);
      return true;
    } on ApiException catch (error) {
      final rejected =
          error.statusCode == 401 ||
          error.statusCode == 403 ||
          error.statusCode == 400;
      _api.clearTokens(forgetStored: rejected);
      return false;
    } catch (_) {
      _api.clearTokens(forgetStored: false);
      return false;
    }
  }
}
