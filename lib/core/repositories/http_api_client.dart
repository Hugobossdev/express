import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../network/network_status.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() =>
      'ApiException($statusCode${code == null ? '' : ', $code'}): $message';
}

/// Small authenticated client shared by Express repositories.
///
/// Access tokens stay in memory. The refresh token is reported through
/// [onRefreshTokenChanged] so a storage adapter can keep the session across
/// app restarts (see `StoredSession`).
class HttpApiClient {
  HttpApiClient({required String baseUrl, http.Client? client})
    : _baseUri = Uri.parse(
        baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
      ),
      _client = client ?? http.Client();

  /// Per-attempt limit; tests shorten it.
  static Duration requestTimeout = const Duration(seconds: 20);

  final Uri _baseUri;
  String get realtimeOrigin =>
      _baseUri.replace(path: '', query: null, fragment: null).toString();
  final http.Client _client;
  String? accessToken;
  String? refreshToken;
  Future<void>? _refreshing;
  int _sessionGeneration = 0;
  int get sessionGeneration => _sessionGeneration;
  final _sessionChanges = StreamController<int>.broadcast(sync: true);
  Stream<int> get sessionChanges => _sessionChanges.stream;
  void Function()? onSessionExpired;

  /// Called with each new refresh token, and with null when the session ends.
  void Function(String? refreshToken)? onRefreshTokenChanged;

  Future<dynamic> get(String path, {bool authenticated = false}) =>
      request('GET', path, authenticated: authenticated);

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
    String? idempotencyKey,
  }) => request(
    'POST',
    path,
    body: body,
    authenticated: authenticated,
    idempotencyKey: idempotencyKey,
  );

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
  }) => request('PATCH', path, body: body, authenticated: authenticated);

  Future<dynamic> put(
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    String? idempotencyKey,
  }) => request(
    'PUT',
    path,
    body: body,
    authenticated: authenticated,
    idempotencyKey: idempotencyKey,
  );

  Future<dynamic> delete(String path, {bool authenticated = true}) =>
      request('DELETE', path, authenticated: authenticated);

  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
    String? idempotencyKey,
    bool retryAfterRefresh = true,
    bool signingOut = false,
  }) async {
    final generation = _sessionGeneration;
    final accessAtStart = accessToken;
    final response = await _send(
      method,
      path,
      body: body,
      authenticated: authenticated,
      idempotencyKey: idempotencyKey,
      signingOut: signingOut,
    );

    if (authenticated && generation != _sessionGeneration) {
      throw const ApiException(
        'La session a changé. Réessaie.',
        statusCode: 401,
      );
    }
    if (response.statusCode == 401 &&
        authenticated &&
        retryAfterRefresh &&
        refreshToken != null) {
      try {
        // A concurrent request may already have rotated this access token.
        if (accessToken == accessAtStart) await _refreshAccessToken();
      } on ApiException catch (error) {
        if (error.statusCode == 401 && generation == _sessionGeneration) {
          clearTokens();
          onSessionExpired?.call();
        }
        rethrow;
      }
      if (generation != _sessionGeneration) {
        throw const ApiException('La session a changé.', statusCode: 401);
      }
      return request(
        method,
        path,
        body: body,
        authenticated: authenticated,
        idempotencyKey: idempotencyKey,
        retryAfterRefresh: false,
        signingOut: signingOut,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (authenticated &&
          response.statusCode == 401 &&
          accessAtStart != null) {
        clearTokens();
        onSessionExpired?.call();
      }
      throw _apiException(response);
    }
    return _decode(response);
  }

  void setTokens(Map<String, dynamic> json) {
    _storeTokens(json);
    _signOutToken = null;
    _sessionGeneration++;
    _sessionChanges.add(_sessionGeneration);
    _refreshing = null;
  }

  void _storeTokens(Map<String, dynamic> json) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    if (access is! String ||
        refresh is! String ||
        access.isEmpty ||
        refresh.isEmpty) {
      throw const ApiException('Réponse d’authentification incomplète.');
    }
    accessToken = access;
    refreshToken = refresh;
    onRefreshTokenChanged?.call(refresh);
  }

  /// Ends the in-memory session. [forgetStored] is false only when a stored
  /// session could not be resumed for a transient reason (offline at startup).
  void clearTokens({bool forgetStored = true}) {
    _sessionGeneration++;
    _sessionChanges.add(_sessionGeneration);
    _refreshing = null;
    accessToken = null;
    refreshToken = null;
    _signOutToken = null;
    if (forgetStored) onRefreshTokenChanged?.call(null);
  }

  String? _signOutToken;

  /// Sign-out: the session leaves memory at once, so no guest request can
  /// carry the departing account's token. Only the revocation requests sent
  /// with `signingOut` (device, then server session) still use it.
  void detachSession() {
    final token = accessToken;
    clearTokens();
    _signOutToken = token;
  }

  /// Resumes a session from a stored refresh token by asking for new tokens.
  /// Throws [ApiException] when the server rejects the token.
  Future<void> restoreSession(String storedRefreshToken) {
    _sessionGeneration++;
    _sessionChanges.add(_sessionGeneration);
    _refreshing = null;
    accessToken = null;
    refreshToken = storedRefreshToken;
    return _refreshAccessToken();
  }

  Future<void> _refreshAccessToken() {
    final running = _refreshing;
    if (running != null) return running;
    late final Future<void> future;
    future = _performRefresh().whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
    _refreshing = future;
    return future;
  }

  Future<void> _performRefresh() async {
    final generation = _sessionGeneration;
    final current = refreshToken;
    if (current == null) {
      throw const ApiException('Session absente.', statusCode: 401);
    }
    final response = await _send(
      'POST',
      '/auth/refresh',
      body: {'refreshToken': current},
      authenticated: false,
      // The server rotates the token even if we stop waiting: give a
      // waking server time to answer instead of losing the new token.
      timeout: const Duration(seconds: 60),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response);
    }
    final payload = _decode(response);
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Réponse de renouvellement invalide.');
    }
    if (generation != _sessionGeneration) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
    _storeTokens(payload);
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
    String? idempotencyKey,
    Duration? timeout,
    bool signingOut = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (authenticated) {
      final token = accessToken ?? (signingOut ? _signOutToken : null);
      if (token != null) headers['Authorization'] = 'Bearer $token';
    }
    if (idempotencyKey != null) headers['Idempotency-Key'] = idempotencyKey;

    final relative = Uri.parse(path.startsWith('/') ? path : '/$path');
    final uri = _baseUri.replace(
      path: '${_baseUri.path}${relative.path}',
      queryParameters: relative.queryParameters.isEmpty
          ? null
          : relative.queryParameters,
    );
    // The hosted API answers in 2 to 13 s when it wakes up: 20 s per try,
    // and reads (safe to repeat) get one more try before "offline".
    for (var attempt = 1; ; attempt++) {
      final lastTry = method != 'GET' || attempt == 2;
      try {
        final streamed = await _client
            .send(
              http.Request(method, uri)
                ..headers.addAll(headers)
                ..body = body == null ? '' : jsonEncode(body),
            )
            .timeout(timeout ?? requestTimeout);
        final response = await http.Response.fromStream(streamed)
            .timeout(timeout ?? requestTimeout);
        NetworkStatus.instance.markReachable();
        return response;
      } on TimeoutException {
        if (!lastTry) continue;
        NetworkStatus.instance.markUnreachable();
        throw const ApiException('Le serveur met trop de temps à répondre.');
      } on http.ClientException {
        if (!lastTry) continue;
        NetworkStatus.instance.markUnreachable();
        throw const ApiException(
          'Le serveur est indisponible. Vérifie la connexion.',
        );
      }
    }
  }

  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw ApiException(
        'Le serveur a renvoyé une réponse invalide.',
        statusCode: response.statusCode,
      );
    }
    if (decoded is Map<String, dynamic> && decoded.containsKey('data')) {
      return decoded['data'];
    }
    return decoded;
  }

  ApiException _apiException(http.Response response) {
    dynamic decoded;
    try {
      decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }
    final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
    return ApiException(
      error is Map<String, dynamic> && error['message'] is String
          ? error['message'] as String
          : 'La requête n’a pas pu aboutir.',
      statusCode: response.statusCode,
      code: error is Map<String, dynamic> ? error['code'] as String? : null,
    );
  }

  /// Sends a customer photo (cake reference, or [kind] `AVATAR`) to private
  /// storage and returns its file id once the server has verified it.
  /// JPEG or PNG, 5 Mo max.
  Future<String> uploadCustomerPhoto(List<int> bytes, {String? kind}) async {
    final mimeType = photoMimeType(bytes);
    if (mimeType == null) {
      throw const ApiException('Formats acceptés : photo JPEG ou PNG.');
    }
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const ApiException('La photo doit faire 5 Mo au plus.');
    }
    final slot = await post(
      '/client/files/upload-url',
      authenticated: true,
      body: {'mimeType': mimeType, 'size': bytes.length, 'kind': ?kind},
    );
    if (slot is! Map ||
        slot['fileId'] is! String ||
        slot['uploadUrl'] is! String) {
      throw const ApiException('Réponse d’envoi invalide.');
    }
    final uploadUrl = Uri.tryParse(slot['uploadUrl'] as String);
    if (uploadUrl == null ||
        !const ['https', 'http'].contains(uploadUrl.scheme)) {
      throw const ApiException('Adresse d’envoi invalide.');
    }
    try {
      // Straight to storage with the signed link: no API token is sent there.
      final response = await _client
          .put(
            uploadUrl,
            headers: {
              for (final e in (slot['headers'] as Map? ?? const {}).entries)
                '${e.key}': '${e.value}',
            },
            body: bytes,
          )
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'La photo n’a pas pu être envoyée.',
          statusCode: response.statusCode,
        );
      }
    } on TimeoutException {
      throw const ApiException('L’envoi de la photo a pris trop de temps.');
    } on http.ClientException {
      throw const ApiException(
        'La photo n’a pas pu être envoyée. Vérifie la connexion.',
      );
    }
    final fileId = slot['fileId'] as String;
    await post('/client/files/$fileId/complete', authenticated: true);
    return fileId;
  }

  /// JPEG or PNG from the file signature (names and extensions can lie).
  static String? photoMimeType(List<int> bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    return null;
  }

  static String newIdempotencyKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
