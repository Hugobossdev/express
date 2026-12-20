import 'dart:async';
import 'dart:math';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_environment.dart';
import '../repositories/http_api_client.dart';
import 'notification_constants.dart';

/// Adapter keeps permission and token lifecycle independently testable.
class PushMessagingClient {
  Future<AuthorizationStatus> status() async =>
      (await FirebaseMessaging.instance.getNotificationSettings())
          .authorizationStatus;
  Future<String?> token() => FirebaseMessaging.instance.getToken(
    vapidKey: kIsWeb ? AppEnvironment.fcmWebVapidKey : null,
  );
  Stream<String> get refreshes => FirebaseMessaging.instance.onTokenRefresh;
  Future<void> deleteToken() => FirebaseMessaging.instance.deleteToken();
}

class NotificationTokenService {
  NotificationTokenService(this._api, {PushMessagingClient? messaging})
    : _messaging = messaging ?? PushMessagingClient();

  final HttpApiClient _api;
  final PushMessagingClient _messaging;
  static const _installationKey = 'miadounou.notification.installation_id';
  static const _disabledKey = 'miadounou.notification.disabled';
  String? _installationId;
  String? _locale;
  StreamSubscription<String>? _refreshSubscription;
  Future<void> _pendingSend = Future.value();
  int _generation = 0;
  bool _active = false;

  Future<bool> register({
    String? locale,
    bool explicitlyEnabled = false,
  }) async {
    final generation = ++_generation;
    _locale = locale;
    _active = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!explicitlyEnabled && prefs.getBool(_disabledKey) == true) {
        return false;
      }
      final status = await _messaging.status();
      if (status != AuthorizationStatus.authorized &&
          status != AuthorizationStatus.provisional) {
        return false;
      }
      if (kIsWeb && AppEnvironment.fcmWebVapidKey.isEmpty) return false;
      final token = await _messaging.token();
      if (generation != _generation || token == null || token.isEmpty) {
        return false;
      }
      _active = true;
      await _queueSend(token, generation);
      if (generation != _generation) return false;
      await prefs.setBool(_disabledKey, false);
      _refreshSubscription ??= _messaging.refreshes.listen((value) {
        if (!_active) return;
        unawaited(
          _queueSend(value, _generation, refresh: true).catchError((Object _) {
            debugPrint('Impossible de synchroniser le jeton push.');
          }),
        );
      });
      return true;
    } catch (_) {
      if (generation == _generation) _active = false;
      debugPrint('Impossible d’activer les notifications push.');
      return false;
    }
  }

  Future<void> unregister({bool disable = false}) async {
    _active = false;
    ++_generation;
    await _refreshSubscription?.cancel();
    _refreshSubscription = null;
    // Finish already submitted registration before deleting this installation.
    await _pendingSend.catchError((Object _) {});
    if (disable) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_disabledKey, true);
    }
    final installationId = await _getInstallationId();
    try {
      await _api.request(
        'DELETE',
        '/devices/current',
        authenticated: true,
        signingOut: true,
        body: {
          'installationId': installationId,
          'appType': NotificationConstants.app,
        },
      );
    } finally {
      // Revoke FCM locally even when the API cannot be reached at logout.
      await _messaging.deleteToken();
    }
  }

  Future<void> _queueSend(
    String token,
    int generation, {
    bool refresh = false,
  }) {
    final operation = _pendingSend.catchError((Object _) {}).then((_) async {
      final installationId = await _getInstallationId();
      if (!_active || generation != _generation) return;
      await _api.request(
        refresh ? 'PUT' : 'POST',
        refresh ? '/devices/token' : '/devices/register',
        authenticated: true,
        body: {
          'fcmToken': token,
          'installationId': installationId,
          'appType': NotificationConstants.app,
          'platform': _platform,
          'deviceName': _platform,
          'appVersion': const String.fromEnvironment(
            'APP_VERSION',
            defaultValue: 'unknown',
          ),
          'locale': _locale ?? 'fr',
        },
      );
    });
    _pendingSend = operation;
    return operation;
  }

  Future<String> _getInstallationId() async {
    if (_installationId != null) return _installationId!;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_installationKey);
    if (stored != null && stored.isNotEmpty) return _installationId = stored;
    final random = Random.secure();
    final value = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await prefs.setString(_installationKey, value);
    return _installationId = value;
  }

  String get _platform => kIsWeb
      ? 'web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.iOS || TargetPlatform.macOS => 'ios',
          _ => 'android',
        };
}
