import 'package:shared_preferences/shared_preferences.dart';

/// Last search terms, kept on this device only (same approach as
/// `PaymentPreferences`). Cleared on sign-out and from Paramètres.
/// Storage failures are ignored: search works without history.
class RecentSearches {
  const RecentSearches._();

  static const _key = 'search.recent';
  static const maxEntries = 8;

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// Puts [query] first, without case-insensitive duplicates. Terms shorter
  /// than two characters are not worth keeping.
  static Future<List<String>> add(String query) async {
    final term = query.trim();
    final current = await load();
    if (term.length < 2) return current;
    final next = [
      term,
      ...current.where((t) => t.toLowerCase() != term.toLowerCase()),
    ].take(maxEntries).toList();
    await _store(next);
    return next;
  }

  static Future<List<String>> remove(String query) async {
    final next = (await load()).where((t) => t != query).toList();
    await _store(next);
    return next;
  }

  static Future<void> clear() => _store(const []);

  static Future<void> _store(List<String> terms) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (terms.isEmpty) {
        await prefs.remove(_key);
      } else {
        await prefs.setStringList(_key, terms);
      }
    } catch (_) {}
  }
}
