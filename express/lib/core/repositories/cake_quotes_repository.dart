import 'package:miadounou/core/repositories/http_api_client.dart';

import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/order_models.dart';

class CakeQuote {
  const CakeQuote(
    this.id,
    this.productName,
    this.description,
    this.status,
    this.version,
    this.requestedTime,
    this.amount,
    this.terms,
    this.expiresAt,
    this.expired, {
    this.orderId,
    this.images = const [],
    this.productionReady = false,
  });
  final String? orderId;
  final List<String> images;
  final bool productionReady;
  final String id, productName, description, status;
  final int version;
  final DateTime requestedTime;
  final int? amount;
  final String? terms;
  final DateTime? expiresAt;
  final bool expired;
  factory CakeQuote.fromJson(Map<String, dynamic> j) => CakeQuote(
    j['id'] as String,
    j['productName'] as String,
    j['description'] as String,
    j['status'] as String,
    j['version'] as int,
    DateTime.parse(j['requestedTime'] as String),
    j['amount'] as int?,
    j['terms'] as String?,
    DateTime.tryParse(j['expiresAt'] as String? ?? ''),
    j['expired'] == true,
    orderId: j['orderId'] as String?,
    images: (j['images'] as List? ?? [])
        .map((e) => e['fileId'] as String)
        .toList(),
    productionReady: j['productionSnapshot'] != null,
  );
}

abstract class CakeQuotesRepository {
  Future<({List<CakeQuote> items, bool hasMore})> list(int page);
  Future<void> create(Map<String, dynamic> body, String key);
  Future<void> accept(CakeQuote quote, String key);
  Future<CakeCheckout> checkout(
    CakeQuote quote,
    String addressId,
    String key,
  ) => throw UnimplementedError();
  Future<DemoOrder> order(CakeCheckout quote) => throw UnimplementedError();
  Future<void> uploadImage(String quoteId, Uint8List bytes) =>
      throw UnimplementedError();
  Future<Uri> imageLink(String quoteId, String fileId) =>
      throw UnimplementedError();
}

class CakeCheckout {
  CakeCheckout(
    this.id,
    this.subtotal,
    this.deliveryFee,
    this.total,
    this.allergens,
    this.terms,
  );
  final String id, terms;
  final int subtotal, deliveryFee, total;
  final List<String> allergens;
}

String cakeImageType(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > 5242880) {
    throw const ApiException('Image limitée à 5 Mio.');
  }
  if (bytes.length >= 8 &&
      bytes.take(8).join(',') == '137,80,78,71,13,10,26,10') {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 255 &&
      bytes[1] == 216 &&
      bytes[2] == 255) {
    return 'image/jpeg';
  }
  throw const ApiException('Choisis une image PNG ou JPEG.');
}

Uri privateCakeUri(dynamic value) {
  final uri = value is String ? Uri.tryParse(value) : null;
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      !(uri.scheme == 'https' ||
          uri.scheme == 'http' &&
              ['localhost', '127.0.0.1', '[::1]'].contains(uri.host))) {
    throw const ApiException('Lien sécurisé invalide.');
  }
  return uri;
}

class HttpCakeQuotesRepository implements CakeQuotesRepository {
  HttpCakeQuotesRepository(
    this.api, {
    this.createOrder,
    http.Client? uploadClient,
    // Public parameter retained for injectable storage transport in tests.
    // ignore: prefer_initializing_formals
  }) : _uploadClient = uploadClient;
  final HttpApiClient api;
  final Future<DemoOrder> Function(String)? createOrder;
  final http.Client? _uploadClient;
  void _check(int epoch) {
    if (epoch != api.sessionVersion) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
  }

  @override
  Future<CakeCheckout> checkout(
    CakeQuote quote,
    String addressId,
    String key,
  ) async {
    final data = await api.post(
      '/cake-quotes/${quote.id}/checkout',
      authenticated: true,
      idempotencyKey: key,
      body: {'addressId': addressId, 'expectedVersion': quote.version},
    );
    return CakeCheckout(
      data['id'] as String,
      data['subtotal'] as int,
      data['deliveryFee'] as int,
      data['total'] as int,
      List<String>.from(data['allergens'] as List),
      data['terms'] as String,
    );
  }

  @override
  Future<DemoOrder> order(CakeCheckout quote) {
    if (createOrder == null) throw const ApiException('Commande indisponible.');
    return createOrder!(quote.id);
  }

  @override
  Future<void> uploadImage(String quoteId, Uint8List bytes) async {
    final type = cakeImageType(bytes);
    final epoch = api.sessionVersion;
    final data = await api.post(
      '/cake-quotes/$quoteId/images/upload-url',
      authenticated: true,
      body: {'mimeType': type, 'size': bytes.length},
    );
    _check(epoch);
    final uri = privateCakeUri(data['uploadUrl']);
    final client = _uploadClient ?? http.Client();
    try {
      // Never send Core authorization to object storage.
      final result = await client
          .put(uri, headers: {'Content-Type': type}, body: bytes)
          .timeout(const Duration(seconds: 60));
      _check(epoch);
      if (result.statusCode < 200 || result.statusCode >= 300) {
        throw const ApiException(
          'Envoi de l’image interrompu. Actualise avant de réessayer.',
        );
      }
      await api.post(
        '/cake-quotes/$quoteId/images/${Uri.encodeComponent(data['fileId'] as String)}/complete',
        authenticated: true,
      );
    } finally {
      if (_uploadClient == null) client.close();
    }
  }

  @override
  Future<Uri> imageLink(String quoteId, String fileId) async {
    final data = await api.get(
      '/cake-quotes/$quoteId/images/$fileId/download-url',
      authenticated: true,
    );
    final seconds = data['expiresIn'];
    if (seconds is! int || seconds < 1 || seconds > 120) {
      throw const ApiException('Lien privé invalide.');
    }
    return privateCakeUri(data['url']);
  }

  @override
  Future<({List<CakeQuote> items, bool hasMore})> list(int page) async {
    final data = await api.get(
      '/cake-quotes?page=$page&limit=25',
      authenticated: true,
    );
    return (
      items: (data['items'] as List)
          .map((e) => CakeQuote.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      hasMore: data['hasMore'] as bool,
    );
  }

  @override
  Future<void> create(Map<String, dynamic> body, String key) async {
    await api.post(
      '/cake-quotes',
      body: body,
      authenticated: true,
      idempotencyKey: key,
    );
  }

  @override
  Future<void> accept(CakeQuote quote, String key) async {
    await api.post(
      '/cake-quotes/${Uri.encodeComponent(quote.id)}/accept',
      body: {'expectedVersion': quote.version},
      authenticated: true,
      idempotencyKey: key,
    );
  }
}
