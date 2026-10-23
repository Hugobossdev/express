import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_storage.dart';

RefreshTokenStore? mobileSessionStore(String environment) =>
    !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)
    ? SecureSessionStore(environment)
    : null;

/// Persist only the refresh token. The non-secret marker fails closed if a
/// process stops midway through writing or deleting the secure value.
class SecureSessionStore implements RefreshTokenStore {
  SecureSessionStore(String environment)
    : key = 'express.refresh.v1.${base64Url.encode(utf8.encode(environment))}';
  final String key;
  final FlutterSecureStorage _secure = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  Future<void> _tail = Future<void>.value();
  @override
  Future<String?> read() async {
    await _tail;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('$key.enabled') != true) return null;
    return _secure.read(key: key);
  }

  @override
  Future<void> write(String? token) {
    final operation = _tail.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await prefs.setBool('$key.enabled', false)) {
          throw const SessionPersistenceException();
        }
      } catch (_) {
        if (token == null) await _secure.delete(key: key);
        rethrow;
      }
      if (token == null) {
        await _secure.delete(key: key);
      } else {
        await _secure.write(key: key, value: token);
        if (!await prefs.setBool('$key.enabled', true)) {
          throw const SessionPersistenceException();
        }
      }
    });
    _tail = operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }
}
