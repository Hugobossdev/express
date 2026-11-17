/// Formatting helpers shared across the app.
class Formatters {
  /// Customer-readable reference for a UUID: "04ED7838". The full id stays
  /// in routes and API calls; support finds it by prefix.
  static String shortId(String id) =>
      id.substring(0, id.length < 8 ? id.length : 8).toUpperCase();

  /// Formats an integer XOF amount: 12500 -> "12 500 FCFA"
  static String price(int amount) => '${groupedNumber(amount)} FCFA';

  static String priceDelta(int amount) {
    if (amount == 0) return 'Inclus';
    final sign = amount > 0 ? '+' : '-';
    return '$sign ${groupedNumber(amount.abs())} FCFA';
  }

  static String groupedNumber(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i != 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
      buffer.write(digits[i]);
    }
    return '${value < 0 ? '-' : ''}$buffer';
  }

  /// Server dates arrive in UTC; they are always shown in the phone's zone.
  static String dateTime(DateTime date) {
    final d = date.toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$day/$month/${d.year} à ${h}h$m';
  }

  static String time(DateTime date) {
    final d = date.toLocal();
    return '${d.hour.toString().padLeft(2, '0')}h${d.minute.toString().padLeft(2, '0')}';
  }
}
