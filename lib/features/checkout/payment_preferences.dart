import 'package:shared_preferences/shared_preferences.dart';

/// Last payment channel and Mobile Money number, remembered on this device
/// only (owner decision of 9 November 2026: no server-side saved methods).
/// Storage failures are ignored: the payment page works without them.
class PaymentPreferences {
  const PaymentPreferences({this.channel, this.phone});
  final String? channel;
  final String? phone;

  static const _channelKey = 'payment.lastChannel';
  static const _phoneKey = 'payment.lastPhone';

  static Future<PaymentPreferences> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return PaymentPreferences(
        channel: prefs.getString(_channelKey),
        phone: prefs.getString(_phoneKey),
      );
    } catch (_) {
      return const PaymentPreferences();
    }
  }

  static Future<void> save({required String channel, String? phone}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_channelKey, channel);
      if (phone != null) await prefs.setString(_phoneKey, phone);
    } catch (_) {}
  }

  /// Sign-out: the next account on a shared device must not see this number.
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_channelKey);
      await prefs.remove(_phoneKey);
    } catch (_) {}
  }
}
