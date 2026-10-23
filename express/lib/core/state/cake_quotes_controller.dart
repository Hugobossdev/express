import 'package:flutter/foundation.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

class CakeQuotesController extends ChangeNotifier {
  CakeQuotesController(this.repository);
  final CakeQuotesRepository repository;
  List<CakeQuote> items = [];
  bool busy = false, hasMore = false;
  String? error;
  int page = 1, _generation = 0;
  bool _disposed = false;
  String? _key;
  Map<String, dynamic>? _request;
  CakeQuote? _acceptance;
  bool get pending => _key != null;
  bool _current(int generation) => !_disposed && generation == _generation;
  void reset() {
    _generation++;
    items = [];
    busy = false;
    hasMore = false;
    page = 1;
    error = null;
    _key = null;
    _request = null;
    _acceptance = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> load({int targetPage = 1}) async {
    if (busy) return;
    final generation = _generation;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final result = await repository.list(targetPage);
      if (!_current(generation)) return;
      items = result.items;
      hasMore = result.hasMore;
      page = targetPage;
    } catch (e) {
      if (_current(generation)) error = _message(e);
    } finally {
      if (_current(generation)) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> submit(Map<String, dynamic> body) async {
    if (busy || pending) return;
    _request = Map.unmodifiable(body);
    _key = HttpApiClient.newIdempotencyKey();
    await retry();
  }

  Future<void> accept(CakeQuote quote) async {
    if (busy || pending) return;
    _acceptance = quote;
    _key = HttpApiClient.newIdempotencyKey();
    await retry();
  }

  Future<void> retry() async {
    if (busy || !pending) return;
    final generation = _generation;
    busy = true;
    error = null;
    notifyListeners();
    var done = false;
    try {
      if (_request != null) {
        await repository.create(_request!, _key!);
      } else {
        await repository.accept(_acceptance!, _key!);
      }
      if (!_current(generation)) return;
      _key = null;
      _request = null;
      _acceptance = null;
      done = true;
    } catch (e) {
      if (!_current(generation)) return;
      error = _message(e);
      // Definite rejection has no effect. An uncertain outcome retains the exact body/key.
      if (e is ApiException &&
          e.statusCode != null &&
          e.statusCode! >= 400 &&
          e.statusCode! < 500 &&
          e.statusCode != 408 &&
          e.statusCode != 429) {
        _key = null;
        _request = null;
        _acceptance = null;
      }
    } finally {
      if (_current(generation)) {
        busy = false;
        notifyListeners();
      }
    }
    if (done && _current(generation)) await load();
  }

  String _message(Object e) =>
      e is ApiException ? e.message : 'Connexion interrompue. Réessaie.';
  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
