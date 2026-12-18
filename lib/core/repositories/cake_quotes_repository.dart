import 'http_api_client.dart';

/// Appels HTTP du Cake Builder (catalogue des gâteaux et devis). Les écrans
/// ne parlent plus à [HttpApiClient] ; le décodage détaillé reste à l'écran.
class CakeQuotesRepository {
  CakeQuotesRepository(this.api);
  final HttpApiClient api;

  static const pageSize = 25;

  // Uri(queryParameters:) encode les valeurs : un curseur contenant « & » ou « + » reste intact.
  static String _path(String path, Map<String, String> query) =>
      query.isEmpty ? path : Uri(path: path, queryParameters: query).toString();

  Future<List<Map<String, dynamic>>> products({
    String? kitchenId,
    String? cursor,
  }) async {
    final data = await api.get(
      _path('/catalog/products', {
        'customization': 'cake',
        'limit': '$pageSize',
        'kitchenId': ?kitchenId,
        'cursor': ?cursor,
      }),
    );
    return [
      for (final row in data as List? ?? []) Map<String, dynamic>.from(row),
    ];
  }

  Future<Map<String, dynamic>> product(String id) async =>
      Map<String, dynamic>.from(await api.get('/catalog/products/$id'));

  Future<Map<String, dynamic>> list({int page = 1, int limit = 20}) async =>
      Map<String, dynamic>.from(
        await api.get(
          _path('/cake-quotes', {'page': '$page', 'limit': '$limit'}),
          authenticated: true,
        ),
      );

  Future<Map<String, dynamic>> detail(String id) async =>
      Map<String, dynamic>.from(
        await api.get('/cake-quotes/$id', authenticated: true),
      );

  Future<Map<String, dynamic>> create(
    Map<String, dynamic> body, {
    required String idempotencyKey,
  }) async => Map<String, dynamic>.from(
    await api.post(
      '/cake-quotes',
      authenticated: true,
      idempotencyKey: idempotencyKey,
      body: body,
    ),
  );

  /// Accepte ou annule un devis ([action] : `accept` ou `cancel`).
  Future<Map<String, dynamic>> act(
    String id,
    String action,
    Map<String, dynamic> body, {
    required String idempotencyKey,
  }) async => Map<String, dynamic>.from(
    await api.post(
      '/cake-quotes/$id/$action',
      authenticated: true,
      idempotencyKey: idempotencyKey,
      body: body,
    ),
  );
}
