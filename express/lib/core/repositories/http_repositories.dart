import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/app_images.dart';
import '../models/cart_models.dart';
import '../models/catalog_models.dart';
import '../models/engagement_models.dart';
import '../models/order_models.dart';
import 'http_api_client.dart';
import 'repositories.dart';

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
  }) async {
    // Request the API's full page so catalogues larger than its default 20
    // products (including the current 40-dish menu) are not truncated.
    final queryParameters = <String, String>{'limit': '100'};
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

    final payload = await _get(
      '/catalog/products',
      queryParameters: queryParameters,
    );
    return _asList(payload)
        .whereType<Map<String, dynamic>>()
        .map(_productFromJson)
        .toList(growable: false);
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
    } on TimeoutException {
      throw const CatalogApiException(
        'Le serveur met trop de temps à répondre.',
      );
    } on http.ClientException {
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

  List<dynamic> _asList(dynamic payload) =>
      payload is List<dynamic> ? payload : const [];

  Category _categoryFromJson(Map<String, dynamic> json) {
    final name = _string(json['name'], fallback: 'Catégorie');
    return Category(
      id: _string(json['id'], fallback: name),
      name: name,
      imageAsset: _imageForCategory(json['slug'] as String?, name),
      tagline: 'Préparé avec soin',
      slug: _string(json['slug']),
    );
  }

  Product _productFromJson(Map<String, dynamic> json) {
    final category = json['category'] is Map<String, dynamic>
        ? json['category'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final name = _string(json['name'], fallback: 'Produit');
    final description = _string(
      json['description'],
      fallback: 'Une recette MIADOUNOU.',
    );
    final basePrice = _int(json['basePriceMinor']);
    final variants =
        (json['variants'] is List<dynamic>
                ? json['variants'] as List<dynamic>
                : const [])
            .whereType<Map<String, dynamic>>()
            .map(
              (variant) => ProductVariant(
                id: _string(
                  variant['id'],
                  fallback: _string(variant['name'], fallback: 'option'),
                ),
                label: _string(variant['name'], fallback: 'Option'),
                priceDelta: _int(variant['priceMinor']) - basePrice,
                available: variant['available'] as bool? ?? true,
              ),
            )
            .toList(growable: false);
    final modifierGroups = _modifierGroups(json['modifierGroups']);
    final metadata = json['metadata'] is Map<String, dynamic>
        ? json['metadata'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final badge = switch ('${metadata['badge'] ?? ''}') {
      'populaire' => ProductBadge.populaire,
      'nouveau' => ProductBadge.nouveau,
      'bestSeller' => ProductBadge.bestSeller,
      'promo' => ProductBadge.promo,
      _ => ProductBadge.none,
    };

    return Product(
      id: _string(json['id'], fallback: name),
      name: name,
      shortDescription: description,
      description: description,
      categoryId: _string(category['id'], fallback: 'plats'),
      basePrice: basePrice,
      // Only the photo attached to this product may represent the actual dish.
      // An empty source renders the shared neutral placeholder.
      imageAsset: _string(json['imageUrl']),
      // This repository consumes the active-products endpoints only.
      available: json['available'] as bool? ?? true,
      configurable:
          json['configurable'] as bool? ??
          (variants.isNotEmpty || modifierGroups.isNotEmpty),
      prepMinutes: _int(json['prepMinutes'], fallback: 20),
      badge: badge,
      allergens: _strings(json['allergens']),
      variants: variants,
      modifierGroups: modifierGroups,
      tags: _strings(json['tags']),
      createdAt:
          DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(_string(json['updatedAt'])) ?? DateTime.now(),
    );
  }

  List<ModifierGroup> _modifierGroups(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map<String, dynamic>>()
        .map((group) {
          final options = group['options'] is List
              ? (group['options'] as List)
                    .whereType<Map<String, dynamic>>()
                    .map(
                      (option) => ModifierOption(
                        id: _string(option['id'], fallback: 'option'),
                        label: _string(
                          option['label'],
                          fallback: _string(option['name'], fallback: 'Option'),
                        ),
                        priceDelta: _int(option['priceDelta']),
                        available: option['available'] as bool? ?? true,
                        allergens: _strings(option['allergens']),
                        incompatibleWith: _strings(option['incompatibleWith']),
                        note: option['note'] as String?,
                      ),
                    )
                    .toList(growable: false)
              : const <ModifierOption>[];
          final selection = '${group['selection']}' == 'single'
              ? ModifierSelection.single
              : ModifierSelection.multiple;
          return ModifierGroup(
            id: _string(group['id'], fallback: 'group'),
            title: _string(group['title'], fallback: 'Personnalisation'),
            subtitle: group['subtitle'] as String?,
            selection: selection,
            min: _int(group['min']),
            max: _int(group['max'], fallback: options.length),
            step: _int(group['step'], fallback: 1),
            options: options,
          );
        })
        .toList(growable: false);
  }

  String _imageForCategory(String? slug, String name) {
    switch ((slug ?? _slugFromCategoryName(name)).toLowerCase()) {
      case 'boissons':
      case 'drinks':
        return AppImages.juice;
      case 'desserts':
        return AppImages.cake;
      case 'accompagnements':
      case 'sides':
        return AppImages.plantain;
      default:
        return AppImages.jollof;
    }
  }

  String _slugFromCategoryName(String value) =>
      value.toLowerCase().replaceAll(RegExp(r"[^a-z0-9]+"), '-');

  String _string(dynamic value, {String fallback = ''}) =>
      value is String && value.isNotEmpty ? value : fallback;

  int _int(dynamic value, {int fallback = 0}) =>
      value is num ? value.round() : int.tryParse('$value') ?? fallback;

  List<String> _strings(dynamic value) => value is List
      ? value.whereType<String>().toList(growable: false)
      : const [];
}

class HttpAuthRepository implements AuthRepository {
  HttpAuthRepository(this._api);
  int _authenticationAttempt = 0;
  String? _deletionKey;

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
    final profile = await _api.get('/me', authenticated: true);
    if (profile is! Map<String, dynamic>) {
      throw const ApiException('Profil invalide pour l’export.');
    }
    final data = <String, dynamic>{
      'formatVersion': 1,
      'generatedAt': DateTime.now().toUtc().toIso8601String(),
      'scope': 'Profil, adresses, commandes, favoris, fidélité, assistance, planifications et abonnements. Export paginé sans instantané transactionnel global.',
      'profile': {
        for (final key in [
          'id',
          'phone',
          'email',
          'displayName',
          'language',
          'notificationPreferences',
        ])
          key: profile[key],
      },
    };
    for (final section in [
      'addresses',
      'orders',
      'favorites',
      'loyalty',
      'tickets',
      'messages',
      'schedules',
      'subscriptions',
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
  Future<Map<String, bool>> saveNotificationPreferences(
    Map<String, bool> preferences,
  ) async => _preferences(
    await _api.patch('/me', body: {'notificationPreferences': preferences}),
  );

  final HttpApiClient _api;
  String? _challengeId;
  String? _destination;

  @override
  Future<void> requestOtp(String destination, {String channel = 'sms'}) async {
    final attempt = ++_authenticationAttempt;
    _challengeId = null;
    _destination = null;
    if (!['sms', 'email'].contains(channel)) {
      throw const ApiException('Choisis SMS ou email.');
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
    if (payload is! Map<String, dynamic> || payload['challengeId'] is! String ||
        (payload['challengeId'] as String).trim().isEmpty) {
      throw const ApiException('Le serveur n’a pas fourni de challenge OTP.');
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
  }

  @override
  Future<bool> verifyOtp(String phone, String code) async {
    final attempt = _authenticationAttempt;
    final challengeId = _challengeId;
    if (challengeId == null || phone != _destination) {
      throw const ApiException('Demande un nouveau code OTP.');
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
    final now = DateTime.now();
    return AppUser(
      id: _string(payload['id'], fallback: 'current-user'),
      fullName: _string(payload['displayName'], fallback: ''),
      phone: _string(payload['phone'], fallback: ''),
      email: payload['email'] as String?,
      createdAt:
          DateTime.tryParse(
            _string(payload['createdAt'], fallback: now.toIso8601String()),
          ) ??
          now,
      updatedAt:
          DateTime.tryParse(
            _string(payload['updatedAt'], fallback: now.toIso8601String()),
          ) ??
          now,
    );
  }

  @override
  Future<AppUser> saveProfile(AppUser user) async {
    final payload = await _api.patch(
      '/me',
      body: {'displayName': user.fullName},
    );
    if (payload is! Map<String, dynamic> || payload['id'] != user.id ||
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
    try {
      await _api.post('/auth/logout', authenticated: true);
    } finally {
      if (attempt == _authenticationAttempt) _api.clearTokens();
    }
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
      if (address.instructions != null) 'instructions': address.instructions,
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
      payload is List<dynamic> ? payload : const [];

  DeliveryZone _zoneFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return DeliveryZone(
      id: json['id'] as String,
      name: json['name'] as String,
      city: json['city'] as String,
      served: json['served'] as bool? ?? false,
      deliveryFee: (json['deliveryFee'] as num?)?.toInt() ?? 0,
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 0,
    );
  }

  Address _addressFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    final now = DateTime.now();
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
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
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
        'items': items.map(_lineJson).toList(growable: false),
        if (coupon != null && coupon.code.trim().isNotEmpty)
          'couponCode': coupon.code.trim().toUpperCase(),
      },
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Devis invalide dans la réponse serveur.');
    }
    return PriceQuote(
      quoteId: payload['id'] as String?,
      subtotal: _int(payload['subtotal']),
      deliveryFee: _int(payload['deliveryFee']),
      serviceFee: _int(payload['serviceFee']),
      discount: _int(payload['discount']),
    );
  }

  @override
  Future<Coupon?> validateCoupon(String code) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) return null;
    // Coupon validity is intentionally checked by the authoritative quote.
    return Coupon(code: normalized, label: 'Coupon à confirmer par le serveur');
  }

  @override
  Future<void> validateCustomization(CartItem item) async {
    await _api.post(
      '/customizations/validate',
      authenticated: true,
      body: _lineJson(item),
    );
  }

  Map<String, dynamic> _lineJson(CartItem item) => {
    'id': item.id,
    'productId': item.productId,
    'variantId': item.variantId,
    'quantity': item.quantity,
    'modifiers': item.modifiers
        .map(
          (modifier) => {
            'groupId': modifier.groupId,
            'optionId': modifier.optionId,
          },
        )
        .toList(growable: false),
    if (item.note != null) 'note': item.note,
  };

  int _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;
}

class HttpCartRepository implements CartRepository {
  HttpCartRepository(this._api);

  final HttpApiClient _api;
  List<CartItem> _guestItems = const [];

  @override
  Future<List<CartItem>> load() async {
    if (_api.accessToken == null) return List.unmodifiable(_guestItems);
    final payload = await _api.get('/cart', authenticated: true);
    if (payload is! Map<String, dynamic>) return const [];
    final items = payload['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(CartItem.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> save(List<CartItem> items) async {
    _guestItems = List.unmodifiable(items);
    if (_api.accessToken == null) return;
    await _api.put(
      '/cart',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {
        'items': items
            .map(
              (item) => {
                'id': item.id,
                'productId': item.productId,
                'variantId': item.variantId,
                'quantity': item.quantity,
                'modifiers': item.modifiers
                    .map(
                      (modifier) => {
                        'groupId': modifier.groupId,
                        'optionId': modifier.optionId,
                      },
                    )
                    .toList(growable: false),
                if (item.note != null) 'note': item.note,
              },
            )
            .toList(growable: false),
      },
    );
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
    return _getTicket(ticketId);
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

  Future<SupportTicket> _getTicket(String id) async {
    final payload = await _api.get('/support/tickets/$id', authenticated: true);
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Ticket introuvable dans la réponse serveur.');
    }
    return _ticketFromJson(payload);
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
  final Map<String, String> _orderKeys = {};
  final Map<String, String> _paymentKeys = {};
  final Map<String, String> _cancelKeys = {};

  @override
  Future<Uri> resumePayment(String orderId) async {
    final intent = await _api.post(
      '/payment-intents',
      authenticated: true,
      idempotencyKey: _paymentKeys.putIfAbsent(
        orderId,
        HttpApiClient.newIdempotencyKey,
      ),
      body: {'orderId': orderId},
    );
    final uri = Uri.tryParse(
      intent is Map<String, dynamic> ? '${intent['checkoutUrl'] ?? ''}' : '',
    );
    if (intent is! Map<String, dynamic> ||
        intent['mock'] == true ||
        uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      throw const ApiException(
        'Le paiement sécurisé est indisponible. Réessaie plus tard.',
      );
    }
    return uri;
  }

  @override
  Future<DemoOrder> cancelOrder(String orderId, String reason) async {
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
  Future<List<DemoOrder>> fetchOrders() async {
    final payload = await _api.get('/orders?limit=100', authenticated: true);
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_orderFromJson).toList(growable: false);
  }

  @override
  Future<DemoOrder?> fetchOrder(String orderId) async {
    try {
      final payload = await _api.get('/orders/$orderId', authenticated: true);
      return payload is Map<String, dynamic> ? _orderFromJson(payload) : null;
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<DemoOrder> createOrder(DemoOrder order, {String? quoteId}) async {
    if (quoteId == null || quoteId.isEmpty) {
      throw const ApiException(
        'Le devis serveur a expiré. Recalcule le panier avant de payer.',
      );
    }
    final createdPayload = await _api.post(
      '/orders',
      authenticated: true,
      idempotencyKey: _orderKeys.putIfAbsent(
        quoteId,
        HttpApiClient.newIdempotencyKey,
      ),
      body: {'quoteId': quoteId, 'paymentMethod': 'cinetpay'},
    );
    if (createdPayload is! Map<String, dynamic>) {
      throw const ApiException('Commande invalide dans la réponse serveur.');
    }
    final orderId = createdPayload['id'];
    if (orderId is! String || orderId.isEmpty) {
      throw const ApiException('Identifiant de commande absent.');
    }
    final intent = await _api.post(
      '/payment-intents',
      authenticated: true,
      idempotencyKey: _paymentKeys.putIfAbsent(
        orderId,
        HttpApiClient.newIdempotencyKey,
      ),
      body: {'orderId': orderId},
    );
    final merged = <String, dynamic>{...createdPayload};
    if (intent is Map<String, dynamic>) {
      merged['checkoutUrl'] = intent['checkoutUrl'];
    }
    return _orderFromJson(merged);
  }

  @override
  Future<DemoOrder> advance(String orderId) async {
    throw const ApiException(
      'Les statuts sont pilotés par la cuisine et le livreur.',
    );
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
    return TrackingSnapshot(
      orderId: orderId,
      deliveryStatus: '${payload['deliveryStatus'] ?? ''}',
      courierLatitude: (position['latitude'] as num?)?.toDouble(),
      courierLongitude: (position['longitude'] as num?)?.toDouble(),
      recordedAt: DateTime.tryParse('${position['recordedAt'] ?? ''}'),
    );
  }

  DemoOrder _orderFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    final now = DateTime.now();
    final items = _list(json['items'])
        .whereType<Map<String, dynamic>>()
        .map((item) {
          return OrderItem(
            id: _string(item['id'], fallback: '${json['id']}-item'),
            productName: _string(item['productName'], fallback: 'Article'),
            imageAsset: _string(item['imageUrl'], fallback: _string(item['imageAsset'])),
            details: _string(item['details']),
            unitPrice: _int(item['unitPrice']),
            quantity: _int(item['quantity']),
          );
        })
        .toList(growable: false);
    final addressJson = json['address'] is Map<String, dynamic>
        ? json['address'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final address = Address(
      id: _string(addressJson['id'], fallback: 'address-${json['id']}'),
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
      createdAt:
          DateTime.tryParse(addressJson['createdAt'] as String? ?? '') ?? now,
      updatedAt:
          DateTime.tryParse(addressJson['updatedAt'] as String? ?? '') ?? now,
    );
    return DemoOrder(
      id: json['id'] as String,
      userId: _string(json['customerId']),
      items: items,
      address: address,
      subtotal: _int(json['subtotal']),
      deliveryFee: _int(json['deliveryFee']),
      serviceFee: _int(json['serviceFee']),
      discount: _int(json['discount']),
      paymentMethodLabel: _string(json['paymentMethod'], fallback: 'Paiement'),
      paymentStatus: _paymentStatus(json['paymentStatus']),
      productionStatus: _productionStatus(json['productionStatus']),
      deliveryStatus: _deliveryStatus(json['deliveryStatus'], json['status']),
      slot: json['requestedAt'] as String?,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
      paymentUrl: json['checkoutUrl'] as String?,
    );
  }

  PaymentStatus _paymentStatus(dynamic value) => switch ('$value') {
    'SUCCEEDED' => PaymentStatus.paid,
    'FAILED' => PaymentStatus.failed,
    'REFUNDED' || 'PARTIALLY_REFUNDED' => PaymentStatus.refunded,
    _ => PaymentStatus.pending,
  };

  ProductionStatus _productionStatus(dynamic value) => switch ('$value') {
    'PREPARING' || 'IN_PROGRESS' => ProductionStatus.preparing,
    'READY' || 'COMPLETED' => ProductionStatus.ready,
    _ => ProductionStatus.queued,
  };

  DeliveryStatus _deliveryStatus(dynamic value, dynamic orderStatus) =>
      '$orderStatus' == 'CANCELED' || '$orderStatus' == 'CANCELLED'
      ? DeliveryStatus.cancelled
      : switch ('$value') {
          'DELIVERED' => DeliveryStatus.delivered,
          'CANCELED' || 'CANCELLED' => DeliveryStatus.cancelled,
          'PICKED_UP' || 'TO_DROPOFF' || 'ARRIVED' => DeliveryStatus.onTheWay,
          'ASSIGNED' || 'OFFERED' => DeliveryStatus.assigned,
          _ =>
            '$orderStatus' == 'CANCELED'
                ? DeliveryStatus.cancelled
                : DeliveryStatus.waiting,
        };

  List<dynamic> _list(dynamic value) => value is List ? value : const [];
  int _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;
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
    final payload = await _api.get(
      '/me/favorites?limit=100',
      authenticated: true,
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items)
        .map((value) {
          final json = value as Map<String, dynamic>;
          final product = json['product'];
          if (product is Map<String, dynamic> && product['id'] is String) {
            return product['id'] as String;
          }
          return json['productId'] as String;
        })
        .toList(growable: false);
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
    return Coupon(
      code: _string(payload['code']),
      label: 'Livraison offerte',
      freeDelivery: payload['freeDelivery'] as bool? ?? true,
    );
  }

  @override
  Future<GroupOrderSession> createGroup(
    String name, {
    int expiresInMinutes = 1440,
  }) async {
    final payload = await _api.post(
      '/group-orders',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {'name': name, 'expiresInMinutes': expiresInMinutes},
    );
    return _groupFromJson(payload);
  }

  @override
  Future<GroupOrderSession> joinGroup(String code) async {
    final payload = await _api.post(
      '/group-orders/join',
      authenticated: true,
      idempotencyKey: HttpApiClient.newIdempotencyKey(),
      body: {'code': code.trim().toUpperCase()},
    );
    return _groupFromJson(payload);
  }

  @override
  Future<void> closeGroup(String id) async {
    await _api.post('/group-orders/$id/close', authenticated: true);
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
  Future<List<Product>> fetchRecommendations({int? budget, String? tag}) async {
    final query = <String, String>{
      if (budget != null) 'budget': '$budget',
      if (tag != null && tag.trim().isNotEmpty) 'tag': tag.trim(),
      'limit': '4',
    };
    final payload = await _api.get(
      '/assistant/recommendations?${Uri(queryParameters: query).query}',
    );
    final items = payload is Map<String, dynamic> ? payload['items'] : payload;
    return _list(items).map(_assistantProductFromJson).toList(growable: false);
  }

  @override
  Future<AssistantInterpretation> interpretOrder(String text) async {
    final payload = await _api.post(
      '/assistant/interpret',
      body: {'text': text},
    );
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Réponse de l’assistant invalide.');
    }
    final items = _list(payload['items']).whereType<Map<String, dynamic>>().map(
      (item) => AssistantOrderItem(
        productId: _string(item['productId']),
        quantity: _int(item['quantity']),
        requiresConfiguration: item['requiresConfiguration'] as bool? ?? false,
      ),
    );
    final ambiguous = _list(payload['ambiguous'])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => AssistantAmbiguousMatch(
            text: _string(item['text']),
            candidateNames: _list(item['candidates'])
                .whereType<Map<String, dynamic>>()
                .map((candidate) => _string(candidate['name']))
                .toList(growable: false),
          ),
        );
    return AssistantInterpretation(
      items: items.toList(growable: false),
      unmatched: _list(payload['unmatched'])
          .whereType<String>()
          .toList(growable: false),
      ambiguous: ambiguous.toList(growable: false),
      requiresConfirmation: payload['requiresConfirmation'] as bool? ?? true,
    );
  }

  GroupOrderSession _groupFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return GroupOrderSession(
      id: _string(json['id']),
      name: _string(json['name'], fallback: 'Commande de groupe'),
      code: _string(json['code']),
      status: _string(json['status'], fallback: 'OPEN'),
      expiresAt:
          DateTime.tryParse(_string(json['expiresAt'])) ?? DateTime.now(),
      participants: _list(json['participants'])
          .whereType<Map<String, dynamic>>()
          .map(
            (participant) => GroupParticipant(
              userId: _string(participant['userId']),
              name: _string(participant['name'], fallback: 'Participant'),
              joinedAt:
                  DateTime.tryParse(_string(participant['joinedAt'])) ??
                  DateTime.now(),
            ),
          )
          .toList(growable: false),
      sharedCheckoutAvailable:
          json['sharedCheckoutAvailable'] as bool? ?? false,
    );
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

  Product _assistantProductFromJson(dynamic value) {
    final json = value as Map<String, dynamic>;
    return Product(
      id: _string(json['id']),
      name: _string(json['name'], fallback: 'Produit'),
      shortDescription: _string(json['description']),
      description: _string(json['description']),
      categoryId: '',
      basePrice: _int(json['basePriceMinor']),
      imageAsset: _string(json['imageUrl']),
      available: true,
      configurable: json['configurable'] as bool? ?? false,
      prepMinutes: _int(json['prepMinutes'], fallback: 20),
      tags: _strings(json['tags']),
      createdAt:
          DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(_string(json['updatedAt'])) ?? DateTime.now(),
    );
  }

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
      data: json['data'] is Map<String, dynamic>
          ? json['data'] as Map<String, dynamic>
          : const {},
    );
  }

  List<dynamic> _list(dynamic value) => value is List ? value : const [];
  int _int(dynamic value, {int fallback = 0}) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? fallback;
  String _string(dynamic value, {String fallback = ''}) =>
      value is String && value.isNotEmpty ? value : fallback;
  List<String> _strings(dynamic value) => value is List
      ? value.whereType<String>().toList(growable: false)
      : const [];
}
