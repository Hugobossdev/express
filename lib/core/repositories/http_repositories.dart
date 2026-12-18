import 'api_values.dart';
import 'catalog_decoder.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/formatters.dart';
import '../data/app_images.dart';
import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../models/order_models.dart';
import 'http_api_client.dart';
import 'repositories.dart';
import '../network/network_status.dart';

CartItem _serverCartLine(dynamic value) {
  final j = ApiValues.map(value, 'ligne panier');
  for (final key in ['id', 'productId', 'productName']) {
    ApiValues.text(j[key], key);
  }
  ApiValues.integer(j['unitBasePrice'], 'prix panier');
  ApiValues.integer(j['quantity'], 'quantité panier', min: 1, max: 20);
  ApiValues.date(j['createdAt'], 'création ligne');
  ApiValues.date(j['updatedAt'], 'actualisation ligne');
  for (final modifier in ApiValues.list(
    j['modifiers'] ?? [],
    'options panier',
  )) {
    final m = ApiValues.map(modifier, 'option panier');
    for (final key in ['groupId', 'groupTitle', 'optionId', 'optionLabel']) {
      ApiValues.text(m[key], key);
    }
    ApiValues.integer(m['priceDelta'], 'supplément panier', min: -2147483647);
    final q = ApiValues.integer(
      m['quantity'] ?? 1,
      'quantité option',
      min: 1,
      max: 100,
    );
    if (m['lineDelta'] != null &&
        ApiValues.integer(m['lineDelta'], 'total option', min: -2147483647) !=
            (m['priceDelta'] as num) * q) {
      throw const ApiException('Montants de la ligne panier incohérents.');
    }
  }
  for (final removal in ApiValues.list(j['removals'] ?? [], 'retraits')) {
    final r = ApiValues.map(removal, 'retrait');
    ApiValues.text(r['id'], 'identifiant retrait');
    ApiValues.text(r['label'], 'nom retrait');
  }
  final line = CartItem.fromJson(j);
  if (line.unitPrice < 0 ||
      (j['unitPrice'] != null &&
          ApiValues.integer(j['unitPrice'], 'prix unitaire') !=
              line.unitPrice) ||
      (j['lineTotal'] != null &&
          ApiValues.integer(j['lineTotal'], 'total ligne') != line.lineTotal)) {
    throw const ApiException('Montants de la ligne panier incohérents.');
  }
  return line;
}

/// Request shape shared by cart, quote, order and validation calls.
Map<String, dynamic> cartLineRequestJson(CartItem item) => {
  'id': item.id,
  'productId': item.productId,
  'variantId': item.variantId,
  'quantity': item.quantity,
  'modifiers': item.modifiers
      .map(
        (m) => {
          'groupId': m.groupId,
          'optionId': m.optionId,
          if (m.quantity > 1) 'quantity': m.quantity,
        },
      )
      .toList(growable: false),
  if (item.removals.isNotEmpty)
    'removals': item.removals.map((r) => r.id).toList(),
  if (item.note != null) 'note': item.note,
  if (item.preferences != null) 'preferences': item.preferences!.toJson(),
};

class CatalogApiException implements Exception {
  const CatalogApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'CatalogApiException($statusCode): $message';
}

/// HTTP implementation for the public catalog endpoints exposed by the API.
/// It deliberately implements only the backend contract that currently exists.
class HttpCatalogRepository implements CatalogRepository {
  HttpCatalogRepository({required String baseUrl, http.Client? client})
    : _baseUri = Uri.parse(
        baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
      ),
      _client = client ?? http.Client();

  final Uri _baseUri;
  final http.Client _client;
  List<Category>? _categories;
  final Map<String, String> _categorySlugs = <String, String>{};

  @override
  Future<List<Category>> fetchCategories() async {
    final payload = await _get('/catalog/categories');
    final categories = <Category>[];
    for (final json in _asList(payload).whereType<Map<String, dynamic>>()) {
      final category = _categoryFromJson(json);
      categories.add(category);
      _categorySlugs[category.id] = _string(
        json['slug'],
        fallback: _slugFromCategoryName(category.name),
      );
    }
    _categories = categories;
    return categories;
  }

  @override
  Future<List<Product>> fetchProducts({
    String? categoryId,
    String? query,
    String? kitchenId,
  }) async {
    // Request the API's full page so catalogues larger than its default 20
    // products (including the current 40-dish menu) are not truncated.
    final queryParameters = <String, String>{
      'limit': '100',
      if (kitchenId != null) 'kitchenId': kitchenId,
    };
    if (query != null && query.trim().isNotEmpty) {
      queryParameters['search'] = query.trim();
    }

    if (categoryId != null && categoryId.isNotEmpty) {
      final categories = _categories ?? await fetchCategories();
      if (categories.any((category) => category.id == categoryId)) {
        queryParameters['categorySlug'] =
            _categorySlugs[categoryId] ?? _slugFromCategoryName(categoryId);
      }
    }

    final result = <Product>[];
    final ids = <String>{};
    String? cursor;
    do {
      final payload = await _get(
        '/catalog/products',
        queryParameters: {
          ...queryParameters,
          if (cursor != null) 'cursor': cursor,
        },
      );
      final rows = _asList(payload).whereType<Map<String, dynamic>>().toList();
      for (final row in rows) {
        final product = _productFromJson(row);
        if (ids.add(product.id)) result.add(product);
      }
      if (rows.length < 100) break;
      final next = rows.last['id'] as String?;
      if (next == null || next == cursor) {
        throw const CatalogApiException('Pagination du catalogue invalide.');
      }
      cursor = next;
    } while (true);
    return result;
  }

  @override
  Future<Product> fetchProduct(String id) async {
    try {
      final payload = await _get('/catalog/products/$id');
      if (payload is! Map<String, dynamic>) {
        throw const CatalogApiException('Produit introuvable.');
      }
      return _productFromJson(payload);
    } on CatalogApiException catch (error) {
      if (error.statusCode == 404) {
        throw const CatalogApiException(
          'Produit introuvable.',
          statusCode: 404,
        );
      }
      rethrow;
    }
  }

  Future<dynamic> _get(
    String path, {
    Map<String, String>? queryParameters,
  }) async {
    late final http.Response response;
    try {
      response = await _client
          .get(
            _baseUri.replace(
              path: '${_baseUri.path}$path',
              queryParameters: queryParameters?.isEmpty == true
                  ? null
                  : queryParameters,
            ),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      NetworkStatus.instance.markReachable();
    } on TimeoutException {
      NetworkStatus.instance.markUnreachable();
      throw const CatalogApiException(
        'Le serveur met trop de temps à répondre.',
      );
    } on http.ClientException {
      NetworkStatus.instance.markUnreachable();
      throw const CatalogApiException(
        'Le serveur est indisponible. Vérifie la connexion.',
      );
    }

    dynamic decoded;
    try {
      decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      throw CatalogApiException(
        'Le serveur a renvoyé une réponse invalide.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      final message =
          error is Map<String, dynamic> && error['message'] is String
          ? error['message'] as String
          : 'Impossible de contacter le catalogue.';
      throw CatalogApiException(message, statusCode: response.statusCode);
    }

    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      return decoded['data'];
    }
    return decoded;
  }

  List<dynamic> _asList(dynamic payload) {
    if (payload is! List ||
        payload.any((row) => row is! Map<String, dynamic>)) {
      throw const CatalogApiException('Réponse catalogue invalide.');
    }
    return payload;
  }

  Category _categoryFromJson(Map<String, dynamic> json) {
    final name = ApiValues.text(json['name'], 'nom catégorie');
    return Category(
      id: ApiValues.text(json['id'], 'identifiant catégorie'),
      name: name,
      imageAsset: _string(
        json['imageUrl'],
        fallback: _imageForCategory(json['slug'] as String?, name),
      ),
      tagline: '',
      slug: _string(json['slug']),
    );
  }

  Product _productFromJson(Map<String, dynamic> json) {
    try {
      return decodeCatalogProduct(json);
    } on FormatException catch (e) {
      throw CatalogApiException(e.message);
    } on TypeError {
      throw const CatalogApiException('Réponse produit invalide.');
    }
  }

  String _imageForCategory(String? slug, String name) {
    switch ((slug ?? _slugFromCategoryName(name)).toLowerCase()) {
      case 'boissons':
      case 'drinks':
        return AppImages.juice;
      case 'desserts':
        return AppImages.cake;
      case 'accompagnements':
      case 'accompagnements-africains':
      case 'sides':
        return AppImages.plantain;
      case 'saveurs-ivoiriennes':
        return AppImages.stew;
      case 'braises-et-alloco':
        return AppImages.fish;
      default:
        return AppImages.jollof;
    }
  }

  String _slugFromCategoryName(String value) =>
      value.toLowerCase().replaceAll(RegExp(r"[^a-z0-9]+"), '-');

  String _string(dynamic value, {String fallback = ''}) =>
      value is String && value.isNotEmpty ? value : fallback;
}

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api);
  int _authenticationAttempt = 0;
  String? _deletionKey;
  void clearPrivateCache() {
    _deletionKey = null;
  }

  @override
  Future<String> requestAccountDeletion() async {
    final payload = await _api.post(
      '/me/deletion-requests',
      authenticated: true,
      idempotencyKey: _deletionKey ??= HttpApiClient.newIdempotencyKey(),
      body: {'confirm': true},
    );
    if (payload is! Map<String, dynamic> ||
        payload['status'] != 'REQUESTED' ||
        payload['ticketId'] is! String ||
        (payload['ticketId'] as String).isEmpty) {
      throw const ApiException(
        'La demande de suppression n’a pas été confirmée. Réessaie.',
      );
    }
    _deletionKey = null;
    return payload['ticketId'] as String;
  }

  @override
  Future<Map<String, dynamic>> exportAccountData() async {
    final data = <String, dynamic>{
      'formatVersion': 2,
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'scope': 'Profil, adresses, commandes, paiements, favoris, fidélité, assistance, messages de livraison, devis gâteau, photos, consentements, notifications, appareils, sessions, planifications, abonnements et avis. Export paginé sans instantané transactionnel global.',
    };
    for (final section in [
      'profile',
      'addresses',
      'orders',
      'payments',
      'favorites',
      'loyalty',
      'tickets',
      'messages',
      'delivery-messages',
      'cake-quotes',
      'files',
      'consents',
      'notifications',
      'devices',
      'sessions',
      'schedules',
      'subscriptions',
      'reviews',
    ]) {
      final rows = <dynamic>[];
      final cursors = <String>{};
      String? cursor;
      do {
        final path =
            '/me/data-export/$section?limit=100${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}';
        final page = await _api.get(path, authenticated: true);
        if (page is! Map<String, dynamic> || page['items'] is! List) {
          throw const ApiException('Export incomplet. Réessaie.');
        }
        rows.addAll(page['items'] as List);
        final next = page['nextCursor'];
        if (next != null && (next is! String || next.isEmpty)) {
          throw const ApiException('Pagination export invalide.');
        }
        cursor = next as String?;
        if (cursor != null && (!cursors.add(cursor) || cursors.length > 1000)) {
          throw const ApiException(
            'Export trop volumineux. Contacte l’assistance.',
          );
        }
      } while (cursor != null);
      data[section] = rows;
    }
    return data;
  }

  Map<String, bool> _preferences(dynamic payload) {
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Préférences invalides.');
    }
    final value = payload['notificationPreferences'];
    if (value == null) return {};
    if (value is! Map) throw const ApiException('Préférences invalides.');
    return {
      for (final entry in value.entries)
        if (entry.key is String && entry.value is bool)
          entry.key as String: entry.value as bool,
    };
  }

  @override
  Future<Map<String, bool>> fetchNotificationPreferences() async =>
      _preferences(await _api.get('/me', authenticated: true));

  @override
  Future<Map<String, bool>> fetchNotificationChannels() async {
    final body = await _api.get('/notifications/channels', authenticated: true);
    if (body is! Map) return const {};
    return {
      for (final entry in body.entries)
        if (entry.value is bool) entry.key.toString(): entry.value as bool,
    };
  }

  @override
  Future<Map<String, bool>> saveNotificationPreferences(
    Map<String, bool> preferences, {
    bool confirmMarketingConsent = false,
  }) async => _preferences(
    await _api.patch(
      '/me',
      body: {
        'notificationPreferences': preferences,
        if (confirmMarketingConsent) 'marketingConsentPolicy': 'offers-v1',
      },
    ),
  );

  final HttpApiClient _api;
  String? _challengeId;
  String? _destination;

  @override
  Future<Duration?> requestOtp(
    String destination, {
    String channel = 'sms',
  }) async {
    final attempt = ++_authenticationAttempt;
    _challengeId = null;
    _destination = null;
    if (!['sms', 'email'].contains(channel)) {
      throw const ApiException('Choisis SMS ou e-mail.');
    }
    final normalized = channel == 'email'
        ? destination.trim().toLowerCase()
        : destination.replaceAll(RegExp(r'[\s()-]'), '');
    final payload = await _api.post(
      '/auth/otp/request',
      body: channel == 'email'
          ? {'channel': 'email', 'email': normalized}
          : {'phone': normalized},
    );
    if (payload is! Map<String, dynamic> ||
        payload['challengeId'] is! String ||
        (payload['challengeId'] as String).trim().isEmpty) {
      throw const ApiException('Le code n’a pas pu être envoyé. Réessaie.');
    }
    if (payload.containsKey('devOtp')) {
      throw const ApiException(
        'L’envoi des codes est momentanément indisponible. Aucun code n’a été envoyé. Réessaie plus tard ou continue sans compte.',
        code: 'OTP_DELIVERY_UNAVAILABLE',
      );
    }
    if (attempt != _authenticationAttempt) {
      throw const ApiException('Cette demande de code a été remplacée.');
    }
    _challengeId = payload['challengeId'] as String;
    _destination = destination;
    final seconds = payload['expiresIn'];
    return seconds is int && seconds > 0 ? Duration(seconds: seconds) : null;
  }

  @override
  Future<bool> verifyOtp(String phone, String code) async {
    final attempt = _authenticationAttempt;
    final challengeId = _challengeId;
    if (challengeId == null || phone != _destination) {
      throw const ApiException('Demande un nouveau code.');
    }
    try {
      final payload = await _api.post(
        '/auth/otp/verify',
        body: {'challengeId': challengeId, 'code': code.trim()},
      );
      if (payload is! Map<String, dynamic>) {
        throw const ApiException('Réponse OTP invalide.');
      }
      if (attempt != _authenticationAttempt) {
        throw const ApiException('Cette connexion a été annulée.');
      }
      _api.setTokens(payload);
      _challengeId = null;
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 401) return false;
      rethrow;
    }
  }

  @override
  Future<AppUser?> fetchCurrentUser() async {
    final payload = await _api.get('/me', authenticated: true);
    if (payload is! Map<String, dynamic>) return null;
    if (payload['id'] is! String || (payload['id'] as String).isEmpty) {
      throw const ApiException('Le serveur n’a pas fourni de profil valide.');
    }
    return _profile(payload);
  }

  @override
  Future<AppUser> saveProfile(AppUser user) async {
    final payload = await _api.patch(
      '/me',
      body: {'displayName': user.fullName},
    );
    if (payload is! Map<String, dynamic> ||
        payload['id'] != user.id ||
        payload['displayName'] is! String ||
        (payload['displayName'] as String).trim().isEmpty) {
      throw const ApiException('Profil invalide dans la réponse serveur.');
    }
    return _userFromJson(payload, fallback: user);
  }

  @override
  Future<void> logout() async {
    final attempt = ++_authenticationAttempt;
    _challengeId = null;
    _destination = null;
    final request = _api.post('/auth/logout', authenticated: true);
    if (attempt == _authenticationAttempt) _api.clearTokens();
    try {
      await request;
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
    }
  }

  String? _contactChallengeId;

  @override
  Future<Duration?> requestContactChange(
    String destination, {
    required String channel,
  }) async {
    _contactChallengeId = null;
    final payload = await _api.post(
      '/me/contact/otp/request',
      authenticated: true,
      body: channel == 'email'
          ? {'channel': 'email', 'email': destination.trim().toLowerCase()}
          : {
              'channel': 'sms',
              'phone': destination.replaceAll(RegExp(r'[\s()-]'), ''),
            },
    );
    if (payload is! Map<String, dynamic> || payload['challengeId'] is! String) {
      throw const ApiException('Le code n’a pas pu être envoyé. Réessaie.');
    }
    if (payload.containsKey('devOtp')) {
      throw const ApiException(
        'L’envoi des codes est momentanément indisponible. Aucun code n’a été envoyé.',
        code: 'OTP_DELIVERY_UNAVAILABLE',
      );
    }
    _contactChallengeId = payload['challengeId'] as String;
    final seconds = payload['expiresIn'];
    return seconds is int && seconds > 0 ? Duration(seconds: seconds) : null;
  }

  @override
  Future<AppUser> verifyContactChange(String code) async {
    final challengeId = _contactChallengeId;
    if (challengeId == null) {
      throw const ApiException('Demande un nouveau code.');
    }
    final payload = await _api.post(
      '/me/contact/otp/verify',
      authenticated: true,
      body: {'challengeId': challengeId, 'code': code.trim()},
    );
    _contactChallengeId = null;
    return _profile(payload);
  }

  @override
  Future<AppUser> updateAvatar(List<int>? bytes) async {
    final fileId = bytes == null
        ? null
        : await _api.uploadCustomerPhoto(bytes, kind: 'AVATAR');
    return _profile(await _api.patch('/me', body: {'avatarFileId': fileId}));
  }

  @override
  Future<String?> fetchAvatarUrl() async {
    try {
      final payload = await _api.get('/me/avatar', authenticated: true);
      final url = payload is Map<String, dynamic> ? payload['url'] : null;
      return url is String && url.startsWith('http') ? url : null;
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  AppUser _profile(dynamic payload) {
    if (payload is! Map<String, dynamic> ||
        payload['id'] is! String ||
        (payload['id'] as String).isEmpty) {
      throw const ApiException('Profil invalide dans la réponse serveur.');
    }
    final now = DateTime.now();
    DateTime date(String key) =>
        DateTime.tryParse(_string(payload[key], fallback: '')) ?? now;
    return AppUser(
      id: payload['id'] as String,
      fullName: _string(payload['displayName'], fallback: ''),
      phone: _string(payload['phone'], fallback: ''),
      email: payload['email'] as String?,
      avatarFileId: payload['avatarFileId'] as String?,
      createdAt: date('createdAt'),
      updatedAt: date('updatedAt'),
    );
  }

  @override
  Future<List<AccountSession>> fetchSessions() async {
    final payload = await _api.get('/me/sessions', authenticated: true);
    return ApiValues.list(payload, 'sessions')
        .map((value) {
          final json = ApiValues.map(value, 'session');
          return AccountSession(
            id: ApiValues.text(json['id'], 'session.id'),
            signedInAt: ApiValues.date(json['createdAt'], 'session.createdAt'),
            lastActiveAt: ApiValues.date(
              json['updatedAt'],
              'session.updatedAt',
            ),
            current: json['current'] == true,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<void> revokeSession(String id) async {
    await _api.delete('/me/sessions/$id');
  }

  AppUser _userFromJson(
    Map<String, dynamic> json, {
    required AppUser fallback,
  }) {
    final now = DateTime.now();
    return AppUser(
      id: _string(json['id'], fallback: fallback.id),
      fullName: _string(json['displayName'], fallback: fallback.fullName),
      phone: _string(json['phone'], fallback: fallback.phone),
      email: json['email'] as String? ?? fallback.email,
      avatarFileId: json.containsKey('avatarFileId')
          ? json['avatarFileId'] as String?
          : fallback.avatarFileId,
      createdAt: fallback.createdAt,
      updatedAt: now,
    );
  }

  String _string(dynamic value, {required String fallback}) =>
      value is String && value.isNotEmpty ? value : fallback;
}

class HttpDeliveryRepository implements DeliveryRepository {
  HttpDeliveryRepository(this._api);

  final HttpApiClient _api;

  @override
  Future<List<DeliveryZone>> fetchZones() async {
    final payload = await _api.get('/delivery/zones');
    return _list(payload).map(_zoneFromJson).toList(growable: false);
  }

  @override
  Future<List<Address>> fetchAddresses() async {
    final payload = await _api.get('/me/addresses', authenticated: true);
    return _list(payload).map(_addressFromJson).toList(growable: false);
  }

  @override
  Future<Address> upsertAddress(Address address) async {
    final body = {
      'zoneId': address.zoneId,
      'label': address.label,
      'line1': address.line1,
      'district': address.district,
      'city': address.city,
      // Always sent: an empty string tells the server to clear the old one.
      'instructions': address.instructions?.trim() ?? '',
      'isDefault': address.isDefault,
      if (address.latitude != null && address.longitude != null) ...{
        'lat': address.latitude,
        'lng': address.longitude,
      },
    };
    final isExisting = RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(address.id);
    final payload = isExisting
        ? await _api.patch('/me/addresses/${address.id}', body: body)
        : await _api.post(
            '/me/addresses',
            body: body,
            authenticated: true,
            idempotencyKey: HttpApiClient.newIdempotencyKey(),
          );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Adresse invalide dans la réponse serveur.');
    }
    return _addressFromJson(payload);
  }

  @override
  Future<void> deleteAddress(String id) async {
    await _api.delete('/me/addresses/$id');
  }

  List<dynamic> _list(dynamic payload) =>
      ApiValues.list(payload, 'zones/adresses');

  DeliveryZone _zoneFromJson(dynamic value) {
    final json = ApiValues.map(value, 'zone');
    return DeliveryZone(
      id: ApiValues.text(json['id'], 'identifiant zone'),
      name: ApiValues.text(json['name'], 'nom zone'),
      city: ApiValues.text(json['city'], 'ville zone'),
      kitchenId: ApiValues.text(json['kitchenId'], 'cuisine de la zone'),
      served: ApiValues.boolean(json['served'], 'desserte zone'),
      deliveryFee: ApiValues.integer(json['deliveryFee'], 'frais zone'),
      etaMinutes: ApiValues.integer(json['etaMinutes'], 'délai zone'),
    );
  }

  Address _addressFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return Address(
      id: json['id'] as String,
      userId: json['userId'] as String? ?? '',
      label: json['label'] as String,
      line1: json['line1'] as String,
      district: json['district'] as String,
      city: json['city'] as String,
      zoneId: json['zoneId'] as String,
      instructions: json['instructions'] as String?,
      isDefault: json['isDefault'] as bool? ?? false,
      latitude: (json['lat'] as num?)?.toDouble(),
      longitude: (json['lng'] as num?)?.toDouble(),
      createdAt: ApiValues.date(json['createdAt'], 'création adresse'),
      updatedAt: ApiValues.date(json['updatedAt'], 'modification adresse'),
    );
  }
}

class HttpPricingRepository implements PricingRepository {
  HttpPricingRepository(this._api);

  final HttpApiClient _api;

  @override
  Future<PriceQuote> quote({
    required List<CartItem> items,
    required DeliveryZone? zone,
    String? addressId,
    Coupon? coupon,
    DateTime? requestedTime,
  }) async {
    if (items.isEmpty) {
      return const PriceQuote(subtotal: 0, deliveryFee: 0, serviceFee: 0);
    }
    // Before an address is selected, show only a non-authoritative subtotal.
    // The server quote is required as soon as checkout has an owned address.
    if (addressId == null || addressId.isEmpty) {
      return PriceQuote(
        subtotal: items.fold(0, (sum, item) => sum + item.lineTotal),
        deliveryFee: 0,
        serviceFee: 0,
        discount: 0,
      );
    }
    final payload = await _api.post(
      '/checkout/quotes',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {
        'addressId': addressId,
        if (requestedTime != null)
          'requestedTime': requestedTime.toUtc().toIso8601String(),
        'items': items.map(_lineJson).toList(growable: false),
        if (coupon != null && coupon.code.trim().isNotEmpty)
          'couponCode': coupon.code.trim().toUpperCase(),
      },
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Devis invalide dans la réponse serveur.');
    }
    final subtotal = ApiValues.integer(payload['subtotal'], 'sous-total devis');
    final deliveryFee = ApiValues.integer(
      payload['deliveryFee'],
      'livraison devis',
    );
    final serviceFee = ApiValues.integer(
      payload['serviceFee'],
      'service devis',
    );
    final discount = ApiValues.integer(payload['discount'], 'remise devis');
    final total = ApiValues.integer(payload['total'], 'total devis');
    if (total != subtotal + deliveryFee + serviceFee - discount) {
      throw const ApiException('Montants du devis incohérents. Réessaie.');
    }
    final expiresAt = ApiValues.date(payload['expiresAt'], 'expiration devis');
    final issuedAt = DateTime.tryParse('${payload['createdAt']}');
    final validFor = issuedAt == null ? null : expiresAt.difference(issuedAt);
    return PriceQuote(
      quoteId: ApiValues.text(payload['id'], 'identifiant devis'),
      expiresAt: expiresAt,
      validFor: validFor == null || validFor.isNegative ? null : validFor,
      items: payload['snapshot'] == null
          ? null
          : ApiValues.list(
              ApiValues.map(payload['snapshot'], 'snapshot devis')['items'],
              'lignes devis',
            ).map(_serverCartLine).toList(),
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      serviceFee: serviceFee,
      discount: discount,
      serverTotal: total,
    );
  }

  @override
  Future<Coupon?> validateCoupon(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    // Coupon validity is intentionally checked by the authoritative quote.
    return Coupon(
      code: normalized,
      label: 'Coupon à confirmer au calcul du devis',
    );
  }

  @override
  Future<void> validateCustomization(CartItem item) async {
    await _api.post(
      '/customizations/validate',
      authenticated: true,
      body: _lineJson(item),
    );
  }

  Map<String, dynamic> _lineJson(CartItem item) => cartLineRequestJson(item);
}

class HttpCartRepository implements CartRepository {
  HttpCartRepository(this._api);
  final HttpApiClient _api;
  List<CartItem> _guestItems = [];
  static const _guestKey = 'cart.guest';
  Future<void>? _restoring;
  String? _updatedAt;
  bool _loaded = false;
  String? _pendingBody, _pendingKey;
  String? _pendingPath;
  Map<String, dynamic>? _pendingPayload;
  bool _pendingPost = false;
  @override
  bool get hasPendingMutation => _pendingBody != null;
  @override
  Future<CartSnapshot> retryPending() {
    if (_pendingBody == null) return loadSnapshot();
    return _write(_pendingPath!, _pendingPayload!, post: _pendingPost);
  }

  /// Panier invité gardé sur l'appareil (comme `RecentSearches`) ; un
  /// stockage indisponible ou corrompu donne un panier vide, sans erreur.
  Future<void> _restoreGuest() => _restoring ??= _readGuest();

  Future<void> _readGuest() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_guestKey);
      if (raw == null || _guestItems.isNotEmpty) return;
      _guestItems = (jsonDecode(raw) as List)
          .map((line) => CartItem.fromJson(line as Map<String, dynamic>))
          .toList();
    } catch (_) {
      _guestItems = [];
    }
  }

  Future<void> _storeGuest(List<CartItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (items.isEmpty) {
        await prefs.remove(_guestKey);
      } else {
        await prefs.setString(
          _guestKey,
          jsonEncode(items.map((i) => i.toJson()).toList()),
        );
      }
    } catch (error) {
      if (kDebugMode) debugPrint('Panier invité non enregistré : $error');
    }
  }

  /// Ne touche pas au disque : la copie reste jusqu'à `clearGuestStore`, une
  /// fois le choix fusion/compte résolu et le panier enregistré côté serveur.
  @override
  Future<List<CartItem>> takeGuestItems() async {
    await _restoreGuest();
    final result = _guestItems;
    _guestItems = [];
    return result;
  }

  @override
  Future<void> clearGuestStore() => _storeGuest(const []);

  @override
  void resetLocal() {
    _guestItems = [];
    _restoring = Future.value();
    _storeGuest(const []);
    _updatedAt = null;
    _loaded = false;
    _pendingBody = null;
    _pendingKey = null;
    _pendingPayload = null;
    _pendingPath = null;
  }

  CartSnapshot _snapshot(dynamic data) {
    if (data is! Map<String, dynamic> || data['items'] is! List) {
      throw const ApiException('Panier invalide. Réessaie.');
    }
    final result = CartSnapshot(
      (data['items'] as List).map(_serverCartLine).toList(),
      updatedAt: data['updatedAt'] as String?,
    );
    _updatedAt = result.updatedAt;
    _loaded = true;
    return result;
  }

  @override
  Future<List<CartItem>> load() async => (await loadSnapshot()).items;
  @override
  Future<void> save(List<CartItem> items) async {
    await saveSnapshot(items);
  }

  @override
  Future<CartSnapshot> loadSnapshot() async {
    if (_api.accessToken == null) {
      await _restoreGuest();
      return CartSnapshot(List.of(_guestItems));
    }
    if (hasPendingMutation) {
      throw const ApiException("Vérifie d’abord l’enregistrement en attente.");
    }
    return _snapshot(await _api.get('/cart', authenticated: true));
  }

  Future<CartSnapshot> _write(
    String path,
    Map<String, dynamic> body, {
    bool post = false,
  }) async {
    final generation = _api.sessionGeneration;
    final encoded = '$path:${jsonEncode(body)}';
    if (_pendingBody != null && _pendingBody != encoded) {
      throw const ApiException(
        'Une sauvegarde reste à confirmer. Réessaie la même action ou recharge le panier.',
      );
    }
    _pendingBody = encoded;
    _pendingPath = path;
    _pendingPayload = body;
    _pendingPost = post;
    _pendingKey ??= HttpApiClient.newIdempotencyKey();
    try {
      final data = post
          ? await _api.post(
              path,
              authenticated: true,
              idempotencyKey: _pendingKey,
              body: body,
            )
          : await _api.put(path, idempotencyKey: _pendingKey, body: body);
      final result = _snapshot(post ? data['cart'] : data);
      _pendingBody = null;
      _pendingKey = null;
      return result;
    } on ApiException catch (e) {
      if (generation == _api.sessionGeneration &&
          e.statusCode != null &&
          e.statusCode! >= 400 &&
          e.statusCode! < 500 &&
          e.statusCode != 408) {
        _pendingBody = null;
        _pendingKey = null;
      }
      rethrow;
    }
  }

  @override
  Future<CartSnapshot> saveSnapshot(List<CartItem> items) async {
    if (_api.accessToken == null) {
      _guestItems = List.of(items);
      _restoring ??= Future.value();
      await _storeGuest(items);
      return CartSnapshot(List.of(items));
    }
    final generation = _api.sessionGeneration;
    if (!_loaded) await loadSnapshot();
    if (generation != _api.sessionGeneration) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
    return _write('/cart', {
      'expectedUpdatedAt': _updatedAt,
      'items': items.map(cartLineRequestJson).toList(),
    });
  }

  @override
  Future<CartSnapshot> reorder(String orderId) async {
    final generation = _api.sessionGeneration;
    if (!_loaded) await loadSnapshot();
    if (generation != _api.sessionGeneration) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
    return _write('/orders/$orderId/reorder', {
      'expectedUpdatedAt': _updatedAt,
    }, post: true);
  }
}

class HttpSupportRepository implements SupportRepository {
  HttpSupportRepository(this._api);

  final HttpApiClient _api;

  @override
  Future<List<SupportTicket>> fetchTickets() async {
    final payload = await _api.get(
      '/support/tickets?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_ticketFromJson).toList(growable: false);
  }

  @override
  Future<SupportTicket> createTicket(
    String subject,
    String body, {
    String? orderId,
  }) async {
    final payload = await _api.post(
      '/support/tickets',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {
        'subject': subject,
        'body': body,
        if (orderId != null) 'orderId': orderId,
      },
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Ticket invalide dans la réponse serveur.');
    }
    return _ticketFromJson(payload);
  }

  @override
  Future<SupportTicket> addMessage(String ticketId, String body) async {
    await _api.post(
      '/support/tickets/$ticketId/messages',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {'body': body},
    );
    return fetchTicket(ticketId);
  }

  @override
  Future<SupportTicket> updateStatus(
    String ticketId,
    TicketStatus status,
  ) async {
    final payload = await _api.patch(
      '/support/tickets/$ticketId/status',
      authenticated: true,
      body: {'status': _statusValue(status)},
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Statut de ticket invalide.');
    }
    return _ticketFromJson(payload);
  }

  @override
  Future<SupportTicket> fetchTicket(String id) async {
    final payload = await _api.get('/support/tickets/$id', authenticated: true);
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Ticket introuvable dans la réponse serveur.');
    }
    final ticket = _ticketFromJson(payload);
    // Le serveur renvoie les messages du plus récent au plus ancien (pagination par curseur).
    final messages = <SupportMessage>[];
    String? cursor;
    var pages = 0;
    do {
      final page = await _api.get(
        '/support/tickets/$id/messages?limit=100'
        '${cursor == null ? '' : '&cursor=$cursor'}',
        authenticated: true,
      );
      if (page is! Map<String, dynamic>) {
        throw const ApiException('Messages de ticket invalides.');
      }
      messages.addAll(_list(page['items']).map(_messageFromJson));
      cursor = page['nextCursor'] as String?;
    } while (cursor != null && ++pages < 10);
    return ticket.copyWith(messages: messages.reversed.toList(growable: false));
  }

  SupportTicket _ticketFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    final now = DateTime.now();
    return SupportTicket(
      id: json['id'] as String,
      subject: json['subject'] as String,
      orderId: json['orderId'] as String?,
      status: _status(json['status']),
      messages: _list(json['messages'])
          .map(_messageFromJson)
          .toList(growable: false),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
    );
  }

  SupportMessage _messageFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return SupportMessage(
      id: json['id'] as String,
      body: json['body'] as String,
      fromUser: json['fromUser'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  TicketStatus _status(dynamic value) => switch ('$value') {
    'IN_PROGRESS' => TicketStatus.inProgress,
    'RESOLVED' => TicketStatus.resolved,
    _ => TicketStatus.open,
  };

  String _statusValue(TicketStatus status) => switch (status) {
    TicketStatus.open => 'OPEN',
    TicketStatus.inProgress => 'IN_PROGRESS',
    TicketStatus.resolved => 'RESOLVED',
  };

  List<dynamic> _list(dynamic value) => value is List ? value : const [];
}

class HttpOrderRepository implements OrderRepository {
  HttpOrderRepository(this._api);
  // A retry of the same server quote must replay the same financial actions,
  // including when the first HTTP response was lost after server commit.
  OrderCreationAttempt? _creationAttempt;
  bool _creating = false;
  @override
  OrderCreationAttempt? get creationAttempt => _creationAttempt;
  @override
  void acknowledgeCartConsumption(String orderId) {
    if (_creationAttempt?.order?.id == orderId) _creationAttempt = null;
  }

  final Map<String, ({String key, String outcome})> _simulationAttempts = {};
  final Map<String, String> _paymentKeys = {};
  // One key per unanswered attempt: a lost response replays the same attempt,
  // an answered one (paid, failed…) lets the next tap start a new attempt.
  final Map<String, ({String fingerprint, String key})> _channelKeys = {};
  final Map<String, PaymentAttempt> _latestAttempts = {};
  @override
  PaymentAttempt? latestAttempt(String orderId) => _latestAttempts[orderId];
  final Map<String, String> _cancelKeys = {};
  void resetLocal() {
    _creationAttempt = null;
    _creating = false;
    _simulationAttempts.clear();
    _paymentKeys.clear();
    _channelKeys.clear();
    _latestAttempts.clear();
    _cancelKeys.clear();
  }

  @override
  Future<PaymentOptions> fetchPaymentOptions() async {
    final value = await _api.get(
      '/checkout/payment-options',
      authenticated: true,
    );
    if (value is Map<String, dynamic>) {
      final cash = value['cashOnDelivery'] == true;
      if (value['provider'] == 'mock' && value['mode'] == 'simulation') {
        return PaymentOptions(
          provider: 'mock',
          mode: PaymentMode.simulation,
          cashOnDelivery: cash,
          channels: _channels(value['channels']),
        );
      }
      if (value['provider'] == 'saspay' && value['mode'] == 'redirect') {
        return PaymentOptions(
          provider: value['provider'] as String,
          mode: PaymentMode.redirect,
          environment: _paymentEnvironment(value['environment']),
          cashOnDelivery: cash,
          channels: _channels(value['channels']),
        );
      }
      // Online payment down but cash allowed: ordering stays possible, cash only.
      if (cash) {
        return const PaymentOptions(
          provider: 'unavailable',
          mode: PaymentMode.unavailable,
          cashOnDelivery: true,
        );
      }
    }
    throw const ApiException(
      'Le paiement est indisponible. Réessaie avant de créer une commande.',
    );
  }

  static const _cardChannel = PaymentChannel(
    id: 'card',
    label: 'Carte bancaire',
    flow: PaymentFlow.redirect,
    requiresPhone: false,
  );

  /// A server without `channels` (older API) still serves its hosted page.
  List<PaymentChannel> _channels(Object? value) {
    if (value is! List) return const [_cardChannel];
    return List.unmodifiable(
      value.map(PaymentChannel.fromJson).whereType<PaymentChannel>(),
    );
  }

  @override
  Future<PaymentAttempt> startChannelPayment(
    String orderId, {
    required String channel,
    String? phone,
    String? otp,
  }) async {
    final payer = <String, String>{
      if (phone != null) 'phone': phone,
      if (otp != null) 'otp': otp,
    };
    // The OTP is single use: it is part of the replay fingerprint, never stored.
    final fingerprint = '$channel|${phone ?? ''}|${otp ?? ''}';
    final current = _channelKeys[orderId];
    final key = current != null && current.fingerprint == fingerprint
        ? current.key
        : HttpApiClient.newIdempotencyKey();
    _channelKeys[orderId] = (fingerprint: fingerprint, key: key);
    final intent = await _api.post(
      '/payment-intents',
      authenticated: true,
      idempotencyKey: key,
      body: {
        'orderId': orderId,
        'channel': channel,
        if (payer.isNotEmpty) 'payer': payer,
      },
    );
    _channelKeys.remove(orderId);
    final attempt = intent is Map<String, dynamic>
        ? _attemptFromJson(intent)
        : null;
    if (attempt == null || intent['orderId'] != orderId) {
      throw const ApiException(
        'Réponse de paiement invalide. Vérifie la commande avant de réessayer.',
      );
    }
    return _latestAttempts[orderId] = attempt;
  }

  PaymentAttempt? _attemptFromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final amount = json['amount'];
    final status = _paymentStatus(json['status']);
    if (id is! String || id.isEmpty || amount is! int || amount < 0) {
      return null;
    }
    if (status == PaymentStatus.unknown) return null;
    final failure = json['failureMessage'];
    final last4 = json['payerPhoneLast4'];
    return PaymentAttempt(
      id: id,
      channel: json['channel'] is String ? json['channel'] as String : null,
      status: status,
      amount: amount,
      nextAction: _nextAction(json['nextAction']),
      failureMessage: failure is String && failure.trim().isNotEmpty
          ? failure
          : null,
      payerPhoneLast4: last4 is String && RegExp(r'^\d{4}$').hasMatch(last4)
          ? last4
          : null,
      environment: _paymentEnvironment(json['environment']),
    );
  }

  PaymentNextAction? _nextAction(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    switch (value['type']) {
      case 'await_confirmation':
        return const AwaitPhoneConfirmation();
      case 'simulation':
        return const SimulateCardPayment();
      case 'redirect':
        final uri = Uri.tryParse('${value['url'] ?? ''}');
        if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
          return null;
        }
        // HTTPS only, except the explicit local Wave simulator (http, mock).
        final localSimulator =
            uri.scheme == 'http' &&
            uri.path.contains('/api/v1/payments/mock/wave/');
        if (uri.scheme != 'https' && !localSimulator) return null;
        return OpenPaymentPage(uri);
    }
    return null;
  }

  @override
  Future<void> simulatePayment(String intentId, String outcome) async {
    final attempt = _simulationAttempts.putIfAbsent(
      intentId,
      () => (key: HttpApiClient.newIdempotencyKey(), outcome: outcome),
    );
    if (attempt.outcome != outcome) {
      throw const ApiException(
        'Vérifie d’abord le résultat de la simulation précédente.',
      );
    }
    await _api.post(
      '/payment-intents/$intentId/simulate',
      authenticated: true,
      idempotencyKey: attempt.key,
      body: {'outcome': attempt.outcome},
    );
  }

  @override
  Future<PaymentLaunch> resumePayment(String orderId) async {
    final intent = await _api.post(
      '/payment-intents',
      authenticated: true,
      idempotencyKey: _paymentKeys.putIfAbsent(
        orderId,
        HttpApiClient.newIdempotencyKey,
      ),
      body: {'orderId': orderId},
    );
    if (intent is Map<String, dynamic> &&
        intent['mock'] == true &&
        intent['provider'] == 'mock' &&
        intent['id'] is String &&
        (intent['id'] as String).isNotEmpty &&
        intent['amount'] is int &&
        (intent['amount'] as int) >= 0 &&
        intent['currency'] == 'XOF') {
      return SimulationPayment(
        id: intent['id'] as String,
        amount: intent['amount'] as int,
        currency: 'XOF',
      );
    }
    final uri = Uri.tryParse(
      intent is Map<String, dynamic> ? '${intent['checkoutUrl'] ?? ''}' : '',
    );
    if (intent is! Map<String, dynamic> ||
        intent['mock'] == true ||
        intent['provider'] != 'saspay' ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const ApiException(
        'Le paiement sécurisé est indisponible. Réessaie plus tard.',
      );
    }
    return RedirectPayment(
      uri,
      environment: _paymentEnvironment(intent['environment']),
    );
  }

  @override
  Future<PaymentRefresh> refreshPayment(String orderId) async {
    final result = await _api.post(
      '/orders/$orderId/payment/refresh',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: const {},
    );
    final status = result is Map<String, dynamic>
        ? _paymentStatus(result['paymentStatus'])
        : PaymentStatus.unknown;
    if (result is! Map<String, dynamic> ||
        result['orderId'] != orderId ||
        status == PaymentStatus.unknown) {
      throw const ApiException(
        'Le résultat du paiement n’a pas pu être vérifié.',
      );
    }
    final attempt = result['attempt'];
    PaymentAttempt? parsed;
    if (attempt is Map<String, dynamic> &&
        attempt['id'] is String &&
        _paymentStatus(attempt['status']) != PaymentStatus.unknown) {
      final failure = attempt['failureMessage'];
      parsed = PaymentAttempt(
        id: attempt['id'] as String,
        channel: attempt['channel'] is String
            ? attempt['channel'] as String
            : null,
        status: _paymentStatus(attempt['status']),
        failureMessage: failure is String && failure.trim().isNotEmpty
            ? failure
            : null,
      );
    }
    final known = _latestAttempts[orderId];
    if (parsed != null && known != null && known.id == parsed.id) {
      _latestAttempts[orderId] = PaymentAttempt(
        id: known.id,
        channel: known.channel,
        status: parsed.status,
        amount: known.amount,
        nextAction: known.nextAction,
        failureMessage: parsed.failureMessage,
        payerPhoneLast4: known.payerPhoneLast4,
        environment: known.environment,
      );
    }
    return PaymentRefresh(
      paymentStatus: status,
      orderConfirmed:
          _orderStatus(result['orderStatus']) == OrderStatus.confirmed,
      orderCancelled:
          _orderStatus(result['orderStatus']) == OrderStatus.cancelled,
      attempt: parsed,
    );
  }

  @override
  Future<CustomerOrder> cancelOrder(String orderId, String reason) async {
    final normalized = reason.trim();
    if (normalized.isEmpty || normalized.length > 1000) {
      throw const ApiException('Indique un motif de 1 à 1000 caractères.');
    }
    final payload = await _api.post(
      '/orders/$orderId/cancel',
      authenticated: true,
      idempotencyKey: _cancelKeys.putIfAbsent(
        '$orderId:$normalized',
        HttpApiClient.newIdempotencyKey,
      ),
      body: {'reason': normalized},
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Réponse d’annulation invalide.');
    }
    return _orderFromJson(payload);
  }

  final HttpApiClient _api;

  @override
  Future<List<CustomerOrder>> fetchOrders() async => (await fetchPage()).items;
  @override
  Future<OrderPageResult<CustomerOrder>> fetchPage({String? before}) async {
    final payload = await _api.get(
      '/orders?limit=100${before == null ? '' : '&before=${Uri.encodeQueryComponent(before)}'}',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return OrderPageResult(
      ApiValues.list(items, 'liste des commandes').map(_orderFromJson).toList(),
      nextCursor: payload is Map<String, dynamic>
          ? payload['nextCursor'] as String?
          : null,
    );
  }

  @override
  Future<CustomerOrder?> fetchOrder(String orderId) async {
    try {
      final payload = await _api.get('/orders/$orderId', authenticated: true);
      if (payload is! Map<String, dynamic>) {
        throw const ApiException('Réponse commande invalide. Réessaie.');
      }
      return _orderFromJson(payload);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<CustomerOrder> createOrder(
    CustomerOrder order, {
    String? quoteId,
    String? instructions,
  }) async {
    if (_creating || _creationAttempt != null) {
      throw const ApiException(
        'Vérifie la création précédente avant de commander à nouveau.',
      );
    }
    if (quoteId == null || quoteId.isEmpty) {
      throw const ApiException(
        'Le devis a expiré. Recalcule le panier avant de payer.',
      );
    }
    _creating = true;
    final generation = _api.sessionGeneration;
    try {
      final options = await fetchPaymentOptions();
      if (generation != _api.sessionGeneration) {
        throw const ApiException('La session a changé.', statusCode: 401);
      }
      final attempt = OrderCreationAttempt(
        key: HttpApiClient.newIdempotencyKey(),
        items: order.items,
        body: {
          'quoteId': quoteId,
          'paymentMethod': _paymentMethodFor(order, options),
          if (instructions != null && instructions.trim().isNotEmpty)
            'instructions': instructions.trim(),
        },
      );
      _creationAttempt = attempt;
      return await _sendCreation(attempt);
    } finally {
      if (generation == _api.sessionGeneration) _creating = false;
    }
  }

  String _paymentMethodFor(CustomerOrder order, PaymentOptions options) {
    if (order.paymentMethodLabel == kCashOnDelivery) {
      if (!options.cashOnDelivery) {
        throw const ApiException(
          'Le paiement à la livraison n’est pas disponible actuellement.',
        );
      }
      return kCashOnDelivery;
    }
    if (!options.online) {
      throw const ApiException(
        'Le paiement en ligne est indisponible. Choisis le paiement à la livraison ou réessaie.',
      );
    }
    return options.provider;
  }

  @override
  Future<CustomerOrder> retryOrderCreation() async {
    final attempt = _creationAttempt;
    if (_creating || attempt == null) {
      throw const ApiException('Aucune création à vérifier.');
    }
    if (attempt.order != null) return attempt.order!;
    _creating = true;
    final generation = _api.sessionGeneration;
    try {
      return await _sendCreation(attempt);
    } finally {
      if (generation == _api.sessionGeneration) _creating = false;
    }
  }

  Future<CustomerOrder> _sendCreation(OrderCreationAttempt attempt) async {
    try {
      final payload = await _api.post(
        '/orders',
        authenticated: true,
        idempotencyKey: attempt.key,
        body: attempt.body,
      );
      if (payload is! Map<String, dynamic> ||
          payload['id'] is! String ||
          (payload['id'] as String).isEmpty) {
        throw const ApiException(
          'Réponse de création inconnue. Vérifie la création.',
        );
      }
      final order = _orderFromJson(payload);
      if (identical(_creationAttempt, attempt)) attempt.order = order;
      return order;
    } on ApiException catch (error) {
      final status = error.statusCode;
      // An HTTP timeout or server failure does not prove a rollback.
      if (status != null &&
          status >= 400 &&
          status < 500 &&
          status != 408 &&
          status != 429 &&
          identical(_creationAttempt, attempt)) {
        _creationAttempt = null;
      }
      rethrow;
    }
  }

  @override
  Future<TrackingSnapshot> fetchTracking(String orderId) async {
    final payload = await _api.get(
      '/orders/$orderId/tracking',
      authenticated: true,
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Suivi invalide dans la réponse serveur.');
    }
    final position = payload['courierPosition'] is Map<String, dynamic>
        ? payload['courierPosition'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final courier = payload['courier'] is Map<String, dynamic>
        ? payload['courier'] as Map<String, dynamic>
        : null;
    final estimate = payload['estimate'] is Map<String, dynamic>
        ? payload['estimate'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final delivery = payload['delivery'] is Map<String, dynamic>
        ? payload['delivery'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final timeline = <TrackingEvent>[
      if (payload['timeline'] is List)
        for (final raw in payload['timeline'] as List)
          if (raw is Map<String, dynamic> &&
              raw['label'] is String &&
              DateTime.tryParse('${raw['at'] ?? ''}') != null)
            TrackingEvent(
              type: '${raw['type'] ?? ''}',
              label: raw['label'] as String,
              at: DateTime.parse('${raw['at']}'),
            ),
    ];
    return TrackingSnapshot(
      orderId: orderId,
      deliveryStatus: '${payload['deliveryStatus'] ?? ''}',
      courierLatitude: (position['latitude'] as num?)?.toDouble(),
      courierLongitude: (position['longitude'] as num?)?.toDouble(),
      recordedAt: DateTime.tryParse('${position['recordedAt'] ?? ''}'),
      customerStatus: payload['customerStatus'] as String?,
      failureReason: payload['failureReason'] as String?,
      courierFirstName: courier?['firstName'] as String?,
      courierVehicleType: courier?['vehicleType'] as String?,
      estimatedReadyAt: DateTime.tryParse('${estimate['readyAt'] ?? ''}'),
      estimatedDeliveryAt: DateTime.tryParse('${estimate['deliveryAt'] ?? ''}'),
      readyAtEstimated: estimate['readyAtEstimated'] == true,
      deliveredAt: DateTime.tryParse('${delivery['deliveredAt'] ?? ''}'),
      timeline: timeline,
      late: payload['late'] == true,
    );
  }

  CustomerOrder _orderFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    final subtotal = ApiValues.integer(json['subtotal'], 'sous-total commande');
    final deliveryFee = ApiValues.integer(
      json['deliveryFee'],
      'frais de livraison',
    );
    final serviceFee = ApiValues.integer(
      json['serviceFee'],
      'frais de service',
    );
    final discount = ApiValues.integer(json['discount'], 'remise');
    final total = ApiValues.integer(json['total'], 'total commande');
    if (total != subtotal + deliveryFee + serviceFee - discount) {
      throw const ApiException(
        'Les montants de la commande sont incohérents. Réessaie ou contacte le support.',
      );
    }
    final items = ApiValues.list(json['items'], 'articles commande')
        .map((raw) {
          final item = ApiValues.map(raw, 'article commande');
          return OrderItem(
            id: ApiValues.text(item['id'], 'identifiant ligne'),
            productName: ApiValues.text(item['productName'], 'nom article'),
            imageAsset: _string(
              item['imageUrl'],
              fallback: _string(item['imageAsset']),
            ),
            details: _string(item['details']),
            unitPrice: ApiValues.integer(item['unitPrice'], 'prix article'),
            quantity: ApiValues.integer(
              item['quantity'],
              'quantité article',
              min: 1,
              max: 20,
            ),
            modifiers: decodeJsonList(
              item['modifiers'],
              SelectedModifier.fromJson,
            ),
            removals: decodeJsonList(
              item['removals'],
              RemovableIngredient.fromJson,
            ),
          );
        })
        .toList(growable: false);
    final addressJson = json['address'] is Map<String, dynamic>
        ? json['address'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final address = Address(
      id: ApiValues.text(addressJson['id'], 'adresse commande'),
      userId: _string(addressJson['userId']),
      label: _string(addressJson['label'], fallback: 'Adresse de livraison'),
      line1: _string(addressJson['line1']),
      district: _string(addressJson['district']),
      city: _string(addressJson['city']),
      zoneId: _string(addressJson['zoneId']),
      instructions: addressJson['instructions'] as String?,
      latitude: (addressJson['lat'] as num?)?.toDouble(),
      longitude: (addressJson['lng'] as num?)?.toDouble(),
      isDefault: addressJson['isDefault'] as bool? ?? false,
      createdAt: ApiValues.date(addressJson['createdAt'], 'création adresse'),
      updatedAt: ApiValues.date(
        addressJson['updatedAt'],
        'modification adresse',
      ),
    );
    return CustomerOrder(
      orderStatus: _orderStatus(json['status']),
      serverTotal: total,
      rawOrderStatus: json['status'] as String?,
      rawPaymentStatus: json['paymentStatus'] as String?,
      rawProductionStatus: json['productionStatus'] as String?,
      rawDeliveryStatus: json['deliveryStatus'] as String?,
      customerStatus: json['customerStatus'] as String?,
      id: ApiValues.text(json['id'], 'identifiant commande'),
      userId: _string(json['customerId']),
      items: items,
      address: address,
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      serviceFee: serviceFee,
      discount: discount,
      simulatedPayment: json['paymentMethod'] == 'mock',
      paymentEnvironment: _paymentEnvironment(json['paymentEnvironment']),
      paymentMethodLabel: switch (json['paymentMethod']) {
        'mock' => 'Paiement simulé, aucun débit',
        'saspay' => _sasPayLabel(json),
        'cash' => kCashOnDeliveryLabel,
        _ => _string(json['paymentMethod'], fallback: 'Paiement'),
      },
      paymentStatus: _paymentStatus(json['paymentStatus']),
      productionStatus: _productionStatus(json['productionStatus']),
      deliveryStatus: _deliveryStatus(json['deliveryStatus']),
      slot: _slotLabel(json['requestedAt']),
      createdAt: ApiValues.date(json['createdAt'], 'création commande'),
      updatedAt: ApiValues.date(json['updatedAt'], 'modification commande'),
      paymentUrl: json['checkoutUrl'] as String?,
    );
  }

  static const _channelLabels = {
    'orange-money-ci': 'Orange Money',
    'mtn-ci': 'MTN MoMo',
    'moov-ci': 'Moov Money',
    'wave-ci': 'Wave',
    'card': 'Carte bancaire',
  };

  /// « Orange Money · SasPay » once a channel was chosen; the label keeps
  /// its « SasPay » marker and the explicit test mode.
  String _sasPayLabel(Map<String, dynamic> json) {
    final channel = _channelLabels[json['paymentChannel']];
    final base = channel == null ? 'SasPay' : '$channel · SasPay';
    return json['paymentEnvironment'] == 'test' ? '$base (test)' : base;
  }

  PaymentEnvironment _paymentEnvironment(dynamic value) => switch (value) {
    'test' => PaymentEnvironment.test,
    'live' => PaymentEnvironment.live,
    _ => PaymentEnvironment.unknown,
  };

  OrderStatus _orderStatus(dynamic value) => switch ('$value') {
    'CREATED' => OrderStatus.created,
    'CONFIRMED' => OrderStatus.confirmed,
    'FULFILLING' => OrderStatus.fulfilling,
    'COMPLETED' => OrderStatus.completed,
    'CANCELED' => OrderStatus.cancelled,
    _ => OrderStatus.unknown,
  };
  PaymentStatus _paymentStatus(dynamic value) => switch ('$value') {
    'PENDING' => PaymentStatus.pending,
    'PROCESSING' => PaymentStatus.processing,
    'SUCCEEDED' => PaymentStatus.paid,
    'FAILED' => PaymentStatus.failed,
    'CANCELED' => PaymentStatus.cancelled,
    'PARTIALLY_REFUNDED' => PaymentStatus.partiallyRefunded,
    'REFUNDED' => PaymentStatus.refunded,
    _ => PaymentStatus.unknown,
  };
  ProductionStatus _productionStatus(dynamic value) => switch ('$value') {
    'NOT_STARTED' => ProductionStatus.notStarted,
    'QUEUED' => ProductionStatus.queued,
    'PREPARING' || 'IN_PROGRESS' => ProductionStatus.preparing,
    'READY' || 'COMPLETED' => ProductionStatus.ready,
    'HANDED_OFF' => ProductionStatus.handedOff,
    'CANCELED' => ProductionStatus.cancelled,
    _ => ProductionStatus.unknown,
  };
  DeliveryStatus _deliveryStatus(dynamic value) => switch ('$value') {
    'UNASSIGNED' => DeliveryStatus.waiting,
    'OFFERED' => DeliveryStatus.offered,
    'ASSIGNED' => DeliveryStatus.assigned,
    'TO_PICKUP' => DeliveryStatus.toPickup,
    'AT_PICKUP' => DeliveryStatus.atPickup,
    'PICKED_UP' => DeliveryStatus.pickedUp,
    'TO_DROPOFF' || 'ARRIVED' => DeliveryStatus.onTheWay,
    'DELIVERED' => DeliveryStatus.delivered,
    'CANCELED' => DeliveryStatus.cancelled,
    'FAILED' => DeliveryStatus.failed,
    'RETURN_REQUIRED' => DeliveryStatus.returnRequired,
    _ => DeliveryStatus.unknown,
  };

  String _string(dynamic value, {String fallback = ''}) =>
      value is String && value.isNotEmpty ? value : fallback;
}

class HttpEngagementRepository
    implements EngagementRepository, FavoritesRepository {
  HttpEngagementRepository(this._api);

  final HttpApiClient _api;

  @override
  Future<List<String>> fetchFavoriteProductIds() async {
    // The catalog is loaded before the client session is restored. Do not
    // call a protected endpoint for a guest session: an empty collection is
    // the correct public-state representation and avoids a spurious 401.
    if (_api.accessToken == null) return const [];
    final ids = <String>[];
    String? cursor;
    do {
      final payload = await _api.get(
        '/me/favorites?limit=100${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}',
        authenticated: true,
      );
      final items = payload is Map<String, dynamic>
          ? payload['items']
          : payload;
      for (final value in _list(items)) {
        final json = value as Map<String, dynamic>;
        final product = json['product'];
        ids.add(
          product is Map<String, dynamic> && product['id'] is String
              ? product['id'] as String
              : json['productId'] as String,
        );
      }
      final next = payload is Map<String, dynamic>
          ? payload['nextCursor']
          : null;
      if (next is String && next == cursor) {
        throw const ApiException('Pagination des favoris invalide.');
      }
      cursor = next is String ? next : null;
    } while (cursor != null);
    return ids;
  }

  @override
  Future<List<String>> fetch() => fetchFavoriteProductIds();

  @override
  Future<void> addFavorite(String productId) async {
    await _api.put('/me/favorites/$productId', authenticated: true);
  }

  @override
  Future<void> add(String productId) => addFavorite(productId);

  @override
  Future<void> removeFavorite(String productId) async {
    await _api.delete('/me/favorites/$productId', authenticated: true);
  }

  @override
  Future<void> remove(String productId) => removeFavorite(productId);

  @override
  Future<List<AppNotification>> fetchNotifications() async {
    final payload = await _api.get(
      '/me/notifications?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_notificationFromJson).toList(growable: false);
  }

  @override
  Future<void> markNotificationRead(String id) async {
    await _api.patch('/me/notifications/$id/read', authenticated: true);
  }

  @override
  Future<int> fetchUnreadNotificationCount() async {
    final payload = await _api.get(
      '/notifications/unread-count',
      authenticated: true,
    );
    return payload is Map<String, dynamic> && payload['count'] is num
        ? (payload['count'] as num).toInt()
        : 0;
  }

  @override
  Future<void> markAllNotificationsRead() async {
    await _api.patch('/notifications/read-all', authenticated: true);
  }

  @override
  Future<LoyaltyAccount> fetchLoyaltyAccount() async {
    final payload = await _api.get('/loyalty/account', authenticated: true);
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Compte fidélité invalide.');
    }
    final rewards = _list(payload['rewards'])
        .map((value) {
          final json = value as Map<String, dynamic>;
          return LoyaltyReward(
            code: _string(json['code']),
            label: _string(json['label'], fallback: 'Récompense'),
            points: _int(json['points']),
            available: json['available'] as bool? ?? false,
            checkoutRedemptionAvailable:
                json['checkoutRedemptionAvailable'] as bool? ?? false,
          );
        })
        .toList(growable: false);
    return LoyaltyAccount(points: _int(payload['points']), rewards: rewards);
  }

  @override
  Future<List<LoyaltyEntry>> fetchLoyaltyEntries() async {
    final payload = await _api.get(
      '/loyalty/entries?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items)
        .map((value) {
          final json = value as Map<String, dynamic>;
          return LoyaltyEntry(
            id: _string(json['id']),
            points: _int(json['points']),
            reason: _string(json['reason'], fallback: 'Mouvement fidélité'),
            createdAt:
                DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now(),
          );
        })
        .toList(growable: false);
  }

  @override
  Future<List<Coupon>> fetchCoupons() async {
    final payload = await _api.get(
      '/me/coupons?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items)
        .map((value) {
          final json = value as Map<String, dynamic>;
          return Coupon(
            startsAt: ApiValues.date(json['startsAt'], 'début coupon'),
            expiresAt: ApiValues.date(json['expiresAt'], 'expiration coupon'),
            active: ApiValues.boolean(json['active'], 'statut coupon'),
            minimumTotal: ApiValues.integer(
              json['minimumTotal'],
              'minimum coupon',
            ),
            usedCount: ApiValues.integer(
              json['usedCount'],
              'utilisations coupon',
            ),
            maxUses: ApiValues.integer(json['maxUses'], 'limite coupon'),
            code: _string(json['code']),
            label: json['freeDelivery'] == true
                ? 'Livraison offerte'
                : 'Coupon personnel',
            discount: _int(json['discount']),
            freeDelivery: json['freeDelivery'] as bool? ?? false,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<Coupon> redeemReward(String rewardCode) async {
    final payload = await _api.post(
      '/loyalty/redeem',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {'rewardCode': rewardCode},
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Coupon fidélité invalide.');
    }
    final coupon = payload['coupon'];
    if (coupon is! Map<String, dynamic>) {
      throw const ApiException('Coupon fidélité invalide.');
    }
    return Coupon(
      code: _string(coupon['code']),
      label: _string(coupon['label'], fallback: 'Livraison offerte'),
      freeDelivery: coupon['freeDelivery'] as bool? ?? true,
      expiresAt: DateTime.tryParse(_string(coupon['expiresAt'])),
    );
  }

  @override
  Future<List<MealSchedule>> fetchSchedules() async {
    final payload = await _api.get('/schedules?limit=100', authenticated: true);
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_scheduleFromJson).toList(growable: false);
  }

  @override
  Future<MealSchedule> createSchedule({
    required String name,
    required int dayOfWeek,
    required String time,
    List<ScheduledMealItem> items = const [],
  }) async {
    final payload = await _api.post(
      '/schedules',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {
        'name': name,
        'dayOfWeek': dayOfWeek,
        'time': time,
        'timezone': 'Africa/Abidjan',
        'enabled': true,
        'items': items
            .map(
              (item) => {
                'productId': item.productId,
                'quantity': item.quantity,
              },
            )
            .toList(growable: false),
      },
    );
    return _scheduleFromJson(payload);
  }

  @override
  Future<MealSchedule> updateSchedule(String id, {bool? enabled}) async {
    final payload = await _api.patch(
      '/schedules/$id/enabled',
      authenticated: true,
      body: {'enabled': enabled ?? true},
    );
    return _scheduleFromJson(payload);
  }

  @override
  Future<void> deleteSchedule(String id) async {
    await _api.delete('/schedules/$id');
  }

  @override
  Future<List<SubscriptionPlan>> fetchSubscriptionPlans() async {
    final payload = await _api.get('/subscriptions/plans');
    return _list(payload)
        .map(_subscriptionPlanFromJson)
        .toList(growable: false);
  }

  @override
  Future<List<MealSubscription>> fetchSubscriptions() async {
    final payload = await _api.get(
      '/subscriptions?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_subscriptionFromJson).toList(growable: false);
  }

  @override
  Future<MealSubscription> createSubscription(String plan) async {
    final payload = await _api.post(
      '/subscriptions',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {'plan': plan},
    );
    return _subscriptionFromJson(payload);
  }

  @override
  Future<MealSubscription> pauseSubscription(String id) async {
    final payload = await _api.post(
      '/subscriptions/$id/pause',
      authenticated: true,
    );
    return _subscriptionFromJson(payload);
  }

  @override
  Future<MealSubscription> cancelSubscription(String id) async {
    final payload = await _api.post(
      '/subscriptions/$id/cancel',
      authenticated: true,
    );
    return _subscriptionFromJson(payload);
  }

  @override
  Future<List<Product>> fetchRecommendations({
    int? budget,
    String? tag,
    String? kitchenId,
  }) async {
    final query = <String, String>{
      if (budget != null) 'budget': '$budget',
      if (kitchenId != null) 'kitchenId': kitchenId,
      if (tag != null && tag.trim().isNotEmpty) 'tag': tag.trim(),
      'limit': '4',
    };
    final payload = await _api.get(
      '/assistant/recommendations?${Uri(queryParameters: query).query}',
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return ApiValues.list(
      items,
      'recommandations',
    ).map(_assistantProductFromJson).toList(growable: false);
  }

  MealSchedule _scheduleFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return MealSchedule(
      id: _string(json['id']),
      name: _string(json['name'], fallback: 'Repas programmé'),
      dayOfWeek: _int(json['dayOfWeek'], fallback: 1),
      time: _string(json['time'], fallback: '12:30'),
      timezone: _string(json['timezone'], fallback: 'Africa/Abidjan'),
      enabled: json['enabled'] as bool? ?? true,
      items: _list(json['items'])
          .whereType<Map<String, dynamic>>()
          .map(
            (item) => ScheduledMealItem(
              productId: _string(item['productId']),
              quantity: _int(item['quantity'], fallback: 1),
            ),
          )
          .toList(growable: false),
      automaticOrderingAvailable:
          json['automaticOrderingAvailable'] as bool? ?? false,
    );
  }

  SubscriptionPlan _subscriptionPlanFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return SubscriptionPlan(
      code: _string(json['code']),
      name: _string(json['name'], fallback: 'Formule'),
      price: _int(json['price']),
      mealsPerWeek: _int(json['mealsPerWeek']),
      currency: _string(json['currency'], fallback: 'XOF'),
      billingPeriod: _string(json['billingPeriod'], fallback: 'WEEK'),
      paymentIntegrationAvailable:
          json['paymentIntegrationAvailable'] as bool? ?? false,
    );
  }

  MealSubscription _subscriptionFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return MealSubscription(
      id: _string(json['id']),
      plan: _string(json['plan']),
      status: _string(json['status'], fallback: 'PENDING_PAYMENT'),
      price: _int(json['price']),
      mealsPerWeek: _int(json['mealsPerWeek']),
      createdAt:
          DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now(),
    );
  }

  Product _assistantProductFromJson(dynamic value) =>
      decodeCatalogProduct(value);

  AppNotification _notificationFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return AppNotification(
      id: _string(json['id']),
      type: _string(json['type']),
      title: _string(json['title'], fallback: 'Notification'),
      body: _string(json['body']),
      createdAt:
          DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now(),
      readAt: DateTime.tryParse(_string(json['readAt'])),
      data: {
        if (json['data'] is Map<String, dynamic>)
          ...json['data'] as Map<String, dynamic>,
        // The inbox envelope carries the canonical action, like push payloads.
        for (final field in ['action', 'route', 'entityType', 'entityId'])
          if (json[field] is String) field: json[field],
      },
    );
  }

  List<dynamic> _list(dynamic value) => value is List ? value : const [];
  int _int(dynamic value, {int fallback = 0}) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? fallback;
  String _string(dynamic value, {String fallback = ''}) =>
      value is String && value.isNotEmpty ? value : fallback;
}

/// The requested delivery time as the customer reads it ("10/11/2026 à 12h00",
/// local time), or null for "as soon as possible".
String? _slotLabel(dynamic requestedAt) {
  final at = requestedAt is String ? DateTime.tryParse(requestedAt) : null;
  return at == null ? null : Formatters.dateTime(at);
}
