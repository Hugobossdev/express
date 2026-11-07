import 'package:flutter/foundation.dart';

class AppEnvironment {
  /// SMS uses Core API; builds can disable it with OTP_SMS_ENABLED=false.
  static const otpSmsEnabled = bool.fromEnvironment(
    'OTP_SMS_ENABLED',
    defaultValue: true,
  );
  static const devApiHost = String.fromEnvironment('DEV_API_HOST');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
  static const externalMapsSearchUrl = String.fromEnvironment(
    'EXTERNAL_MAPS_SEARCH_URL',
  );

  static bool isHttpUrl(String value, {bool release = kReleaseMode}) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'https' ||
            (!release &&
                uri.scheme == 'http' &&
                (const [
                      'localhost',
                      '127.0.0.1',
                      '::1',
                      '10.0.2.2',
                    ].contains(uri.host) ||
                    (devApiHost.isNotEmpty && uri.host == devApiHost)))) &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  static bool get apiConfigured =>
      isHttpUrl(apiBaseUrl) &&
      !Uri.parse(apiBaseUrl).hasQuery &&
      !Uri.parse(apiBaseUrl).hasFragment;

  static Uri? externalMapPosition(double latitude, double longitude) {
    if (!isHttpUrl(externalMapsSearchUrl)) return null;
    final base = Uri.parse(externalMapsSearchUrl);
    return base.replace(
      queryParameters: {
        ...base.queryParameters,
        'api': '1',
        'query': '$latitude,$longitude',
      },
    );
  }

  /// Retained for source compatibility. Business demo mode has been removed;
  /// USE_DEMO_DATA cannot reconnect the application to synthetic repositories.
  static const bool useDemoData = false;

  /// Public Web Push key provided by the environment at build time.
  static const fcmWebVapidKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');

  const AppEnvironment._();
}
