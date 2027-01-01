import 'dart:convert';

import '../models/cart_models.dart';
import 'http_api_client.dart';
import 'http_repositories.dart';

class SavedComposition {
  SavedComposition.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      version = j['version'] as int,
      served = j['served'] as bool? ?? true,
      item = CartItem.fromJson({
        ...Map<String, dynamic>.from(j['line'] as Map),
        'id': j['id'],
        'createdAt': j['createdAt'],
        'updatedAt': j['updatedAt'],
      });

  final String id, name;
  final int version;

  /// Faux quand la cuisine demandée ne propose pas ce plat.
  final bool served;

  /// Les choix enregistrés, au format d'un article du panier.
  final CartItem item;
}

/// Vrai si la demande a pu aboutir malgré l'erreur : la renvoyer telle quelle.
bool unconfirmed(Object error) {
  final status = error is ApiException ? error.statusCode ?? 0 : 0;
  return status < 400 || status >= 500 || status == 408;
}

/// Un envoi resté sans réponse repart avec la même clé s'il a le même contenu : jamais de doublon.
class RetriedWrites {
  RetriedWrites(this._api);
  final HttpApiClient _api;
  ({String request, String key})? _pending;

  Future<dynamic> send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final request = '$method $path ${jsonEncode(body)}';
    final attempt = _pending?.request == request
        ? _pending!
        : (request: request, key: HttpApiClient.newIdempotencyKey());
    _pending = attempt;
    try {
      final data = await _api.request(
        method,
        path,
        body: body,
        authenticated: true,
        idempotencyKey: attempt.key,
      );
      _pending = null;
      return data;
    } catch (error) {
      if (!unconfirmed(error)) _pending = null;
      rethrow;
    }
  }
}

class CompositionsRepository {
  CompositionsRepository(this._api) : _writes = RetriedWrites(_api);
  final HttpApiClient _api;
  final RetriedWrites _writes;

  Future<List<SavedComposition>> list() async {
    final data = await _api.get('/me/compositions', authenticated: true) as Map;
    return [for (final row in data['items'] as List) _parse(row)];
  }

  /// La ligne revient traduite dans les plats de [kitchenId].
  Future<SavedComposition> open(String id, {String? kitchenId}) async => _parse(
    await _api.get(
      '/me/compositions/${Uri.encodeComponent(id)}${kitchenId == null ? '' : '?kitchenId=${Uri.encodeQueryComponent(kitchenId)}'}',
      authenticated: true,
    ),
  );

  Future<SavedComposition> create(String name, CartItem item) =>
      _write('POST', '/me/compositions', {'name': name, 'line': _line(item)});

  Future<SavedComposition> duplicate(SavedComposition source) =>
      _write('POST', '/me/compositions', {'sourceId': source.id});

  Future<SavedComposition> rename(SavedComposition saved, String name) =>
      _write('PUT', '/me/compositions/${saved.id}', {
        'version': saved.version,
        'name': name,
      });

  Future<SavedComposition> update(SavedComposition saved, CartItem item) =>
      _write('PUT', '/me/compositions/${saved.id}', {
        'version': saved.version,
        'line': _line(item),
      });

  Future<void> delete(SavedComposition saved) async {
    try {
      await _api.delete('/me/compositions/${saved.id}');
    } on ApiException catch (error) {
      // Déjà supprimée, ici ou sur un autre appareil.
      if (error.statusCode != 404) rethrow;
    }
  }

  Map<String, dynamic> _line(CartItem item) =>
      cartLineRequestJson(item)..remove('id');

  Future<SavedComposition> _write(
    String method,
    String path,
    Map<String, dynamic> body,
  ) async => _parse(await _writes.send(method, path, body));

  SavedComposition _parse(Object? row) =>
      SavedComposition.fromJson(Map<String, dynamic>.from(row as Map));
}
