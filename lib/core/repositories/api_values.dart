/// Strict decoding at the HTTP boundary. Display placeholders belong in widgets.
class ApiValues {
  static Never invalid(String field) =>
      throw FormatException('Réponse serveur invalide : $field.');
  static Map<String, dynamic> map(dynamic value, String field) =>
      value is Map<String, dynamic> ? value : invalid(field);
  static List<dynamic> list(dynamic value, String field) =>
      value is List ? value : invalid(field);
  static String text(dynamic value, String field) =>
      value is String && value.trim().isNotEmpty ? value : invalid(field);
  static int integer(
    dynamic value,
    String field, {
    int min = 0,
    int max = 2147483647,
  }) =>
      value is num &&
          value.isFinite &&
          value == value.roundToDouble() &&
          value >= min &&
          value <= max
      ? value.toInt()
      : invalid(field);
  static bool boolean(dynamic value, String field) =>
      value is bool ? value : invalid(field);
  static DateTime date(dynamic value, String field) {
    if (value is! String) invalid(field);
    final parts = RegExp(
      r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$',
    ).firstMatch(value);
    if (parts == null) invalid(field);
    final year = int.parse(parts[1]!);
    final month = int.parse(parts[2]!);
    final day = int.parse(parts[3]!);
    if (month < 1 ||
        month > 12 ||
        day < 1 ||
        day > DateTime.utc(year, month + 1, 0).day ||
        int.parse(parts[4]!) > 23 ||
        int.parse(parts[5]!) > 59 ||
        int.parse(parts[6]!) > 59) {
      invalid(field);
    }
    final parsed = DateTime.tryParse(value);
    return parsed ?? invalid(field);
  }

  static List<String> strings(dynamic value, String field) {
    final values = list(value, field);
    if (values.any((e) => e is! String)) invalid(field);
    return values.cast<String>();
  }
}
