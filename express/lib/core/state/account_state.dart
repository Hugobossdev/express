import 'package:flutter/foundation.dart';

class AccountChanged implements Exception {
  const AccountChanged();

  @override
  String toString() => 'La session a changé. Recommence depuis ton compte.';
}

/// Invalidates asynchronous work before another account can reuse a store.
abstract class AccountState extends ChangeNotifier {
  int _epoch = 0;
  bool _disposed = false;
  int get accountEpoch => _epoch;
  bool isCurrentAccount(int epoch) => !_disposed && epoch == _epoch;

  void checkAccount(int epoch) {
    if (!isCurrentAccount(epoch)) throw const AccountChanged();
  }

  Future<T> accountRequest<T>(Future<T> Function() request) async {
    final epoch = _epoch;
    checkAccount(epoch);
    try {
      final result = await request();
      checkAccount(epoch);
      return result;
    } catch (_) {
      checkAccount(epoch);
      rethrow;
    }
  }

  @protected
  void invalidateAccount() => _epoch++;

  void resetAccount();

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    super.dispose();
  }
}
