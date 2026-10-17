import 'dart:async';
import 'dart:math';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_environment.dart';
import '../repositories/http_api_client.dart';
import 'notification_constants.dart';

class NotificationTokenService {
  NotificationTokenService(this._api);

  final HttpApiClient _api;
  static const _installationKey = 'miadounou.notification.installation_id';
  String? _installationId;
  StreamSubscription<String>? _refreshSubscription;

  Future<void> register({String? locale}) async {
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final configuredVapidKey = AppEnvironment.fcmWebVapidKey;
      if (kIsWeb && configuredVapidKey.isEmpty) {
        debugPrint(
            'FCM Web token non enregistré : FCM_WEB_VAPID_KEY est requis.');
        return;
      }
      final token = await FirebaseMessaging.instance.getToken(
        // A project-specific public key is injected at build time with
        // --dart-define=FCM_WEB_VAPID_KEY=....
        vapidKey: kIsWeb && configuredVapidKey.isNotEmpty
            ? configuredVapidKey
            : null,
      );
      if (token == null || token.isEmpty) return;
      await _send(token, locale: locale);
      _refreshSubscription ??=
          FirebaseMessaging.instance.onTokenRefresh.listen((value) async {
        try {
          await _send(value, locale: locale);
        } catch (error) {
          debugPrint('FCM token refresh failed: $error');
        }
      });
    } catch (error) {
      debugPrint('FCM registration failed: $error');
    }
  }

  Future<void> unregister() async {
    final installationId = _installationId ?? await _getInstallationId();
    try {
      await _api.request('DELETE', '/devices/current',
          authenticated: true, body: {'installationId': installationId});
    } finally {
      await _refreshSubscription?.cancel();
      _refreshSubscription = null;
    }
  }

  Future<void> _send(String token, {String? locale}) async {
    final installationId = await _getInstallationId();
    await _api.post('/devices/register', authenticated: true, body: {
      'fcmToken': token,
      'installationId': installationId,
      'app': NotificationConstants.app,
      'platform': _platform,
      'deviceName': _platform,
      'appVersion':
          const String.fromEnvironment('APP_VERSION', defaultValue: 'unknown'),
      'locale': locale ?? 'fr',
    });
  }

  Future<String> _getInstallationId() async {
    final existing = _installationId;
    if (existing != null) return existing;
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_installationKey);
    if (stored != null && stored.isNotEmpty) return _installationId = stored;
    final random = Random.secure();
    final value = List<int>.generate(16, (_) => random.nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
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
