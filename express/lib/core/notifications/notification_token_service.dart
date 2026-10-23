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
  int _generation = 0;
  Future<void>? _registration;

  Future<void> register({String? locale}) async {
    final generation = _generation;
    final version = _api.sessionVersion;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      final configuredVapidKey = AppEnvironment.fcmWebVapidKey;
      if (kIsWeb && configuredVapidKey.isEmpty) {
        debugPrint(
          'FCM Web token non enregistré : FCM_WEB_VAPID_KEY est requis.',
        );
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
      if (generation != _generation || version != _api.sessionVersion) return;
      await _send(
        token,
        locale: locale,
        version: version,
        generation: generation,
      );
      if (generation != _generation || version != _api.sessionVersion) return;
      _refreshSubscription ??= FirebaseMessaging.instance.onTokenRefresh.listen(
        (value) async {
          try {
            if (generation != _generation || version != _api.sessionVersion) {
              return;
            }
            await _send(
              value,
              locale: locale,
              version: version,
              generation: generation,
            );
          } catch (error) {
            debugPrint('FCM token refresh failed: $error');
          }
        },
      );
    } catch (error) {
      debugPrint('FCM registration failed: $error');
    }
  }

  Future<void> unregister() async {
    _generation++;
    final previousSession = _api.sessionSnapshot();
    final subscription = _refreshSubscription;
    _refreshSubscription = null;
    await subscription?.cancel();
    // Complete a registration already sent before deleting it. A registration
    // still preparing its installation id is rejected by the generation guard.
    try {
      await _registration;
    } catch (_) {
      // Logout invalidates the live API response, but revocation must continue.
    }
    final installationId = _installationId ?? await _getInstallationId();
    await previousSession.request(
      'DELETE',
      '/devices/current',
      authenticated: true,
      body: {'installationId': installationId},
    );
  }

  Future<void> _send(
    String token, {
    String? locale,
    required int version,
    required int generation,
  }) async {
    final installationId = await _getInstallationId();
    if (version != _api.sessionVersion || generation != _generation) return;
    final registration = _api
        .post(
          '/devices/register',
          authenticated: true,
          body: {
            'fcmToken': token,
            'installationId': installationId,
            'app': NotificationConstants.app,
            'platform': _platform,
            'deviceName': _platform,
            'appVersion': const String.fromEnvironment(
              'APP_VERSION',
              defaultValue: 'unknown',
            ),
            'locale': locale ?? 'fr',
          },
        )
        .then<void>((_) {});
    _registration = registration;
    try {
      await registration;
    } finally {
      if (identical(_registration, registration)) _registration = null;
    }
  }

  Future<String> _getInstallationId() async {
    final existing = _installationId;
    if (existing != null) return existing;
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
