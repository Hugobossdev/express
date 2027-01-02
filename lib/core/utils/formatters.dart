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

  static const _days = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  static const _months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  static DateTime _utc(String day) => DateTime.parse('${day}T00:00:00Z');
  static String _dayOfMonth(DateTime at) => at.day == 1 ? '1er' : '${at.day}';

  /// Un jour `AAAA-MM-JJ` sans fuseau : « lundi 4 janvier ».
  static String day(String day) {
    final at = _utc(day);
    return '${_days[at.weekday - 1]} ${_dayOfMonth(at)} ${_months[at.month - 1]}';
  }

  /// Le jour d'un instant à Abidjan, à l'heure UTC toute l'année.
  static String dayOf(DateTime at) =>
      day(at.toUtc().toIso8601String().substring(0, 10));

  /// Jours triés, lundi = 1 : « du lundi au vendredi », « lundi, mercredi ».
  static String weekdays(List<int> days) {
    if (days.length == 7) return 'tous les jours';
    final sorted = [...days]..sort();
    return sorted.length > 2 && sorted.last - sorted.first == sorted.length - 1
        ? 'du ${_days[sorted.first - 1]} au ${_days[sorted.last - 1]}'
        : [for (final day in sorted) _days[day - 1]].join(', ');
  }

  /// « Aujourd’hui, mardi 29 décembre », selon le jour de la cuisine.
  static String dayLabel(String date, {required String today}) {
    final name = day(date);
    return switch (_utc(date).difference(_utc(today)).inDays) {
      0 => 'Aujourd’hui, $name',
      1 => 'Demain, $name',
      _ => name[0].toUpperCase() + name.substring(1),
    };
  }

  /// La semaine d'un lundi : « 4 – 10 janvier », ou « 28 décembre – 3 janvier ».
  static String week(String monday) {
    final first = _utc(monday), last = first.add(const Duration(days: 6));
    final month = first.month == last.month
        ? ''
        : ' ${_months[first.month - 1]}';
    return '${_dayOfMonth(first)}$month – ${_dayOfMonth(last)} ${_months[last.month - 1]}';
  }

  /// Le jour situé [days] jours plus loin.
  static String addDays(String day, int days) =>
      _utc(day).add(Duration(days: days)).toIso8601String().substring(0, 10);

  static String mondayOf(String day) => addDays(day, 1 - _utc(day).weekday);
}
