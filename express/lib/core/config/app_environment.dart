class AppEnvironment {
  /// SMS uses Core API; builds can disable it with OTP_SMS_ENABLED=false.
  static const otpSmsEnabled = bool.fromEnvironment(
    'OTP_SMS_ENABLED',
    defaultValue: true,
  );
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/api/v1',
  );

  /// Demo mode is opt-in. The real API remains the default runtime path.
  static const useDemoData = bool.fromEnvironment(
    'USE_DEMO_DATA',
    defaultValue: false,
  );

  /// Public Web Push key for the Firebase staging project. It is safe to
  /// expose in the browser; production must provide its own build define.
  static const fcmWebVapidKey = String.fromEnvironment(
    'FCM_WEB_VAPID_KEY',
    defaultValue: 'BLTEq2g8u8Leku2M1QJSQlDhoTeL36YnmQfggsKFVRj-sMsvXDPH-c1QRxpxTSGhGFShvyPxdlrIIhvelv9RBOw',
  );

  const AppEnvironment._();
}
