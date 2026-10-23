import 'session_storage.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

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
/// Access tokens remain in memory; the optional mobile store holds only the
/// rotating refresh token, scoped to this API environment.
class HttpApiClient {
  HttpApiClient({
    required String baseUrl,
    http.Client? client,
    RefreshTokenStore? sessionStore,
  }) : _baseUri = Uri.parse(
         baseUrl.endsWith('/')
             ? baseUrl.substring(0, baseUrl.length - 1)
             : baseUrl,
       ),
       // ignore: prefer_initializing_formals
       _sessionStore = sessionStore,
       _client = client ?? http.Client() {
    if (!['http', 'https'].contains(_baseUri.scheme) ||
        _baseUri.host.isEmpty ||
        _baseUri.userInfo.isNotEmpty ||
        _baseUri.hasQuery ||
        _baseUri.hasFragment) {
      throw const FormatException(
        'L’URL API doit être une adresse HTTP(S) sans identifiants, paramètres ni fragment.',
      );
    }
  }

  final Uri _baseUri;
  final http.Client _client;
  final RefreshTokenStore? _sessionStore;
  void Function()? onSessionExpired;
  Future<void> _storageWork = Future<void>.value();
  bool _storageFailed = false;

  void _persistToken(String? token) {
    final store = _sessionStore;
    if (store == null) return;
    final version = _sessionVersion;
    _storageWork = _storageWork
        .then((_) => store.write(token))
        .then<void>(
          (_) {
            if (version == _sessionVersion) _storageFailed = false;
          },
          onError: (Object _, StackTrace __) {
            if (version == _sessionVersion) _storageFailed = true;
          },
        );
  }

  Future<void> flushSessionStorage() async {
    await _storageWork;
    if (_storageFailed) throw const SessionPersistenceException();
  }

  Future<bool> restoreSession() async {
    final store = _sessionStore;
    if (store == null) return false;
    final version = _sessionVersion;
    final token = await store.read();
    if (version != _sessionVersion) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
    if (token == null || token.isEmpty) return false;
    _refreshToken = token;
    try {
      await _refreshAccessToken();
      return true;
    } on ApiException catch (error) {
      if (version != _sessionVersion) rethrow;
      if (error.statusCode == 401 || error.statusCode == 403) {
        clearTokens();
        await flushSessionStorage();
        return false;
      }
      rethrow;
    }
  }

  String? _accessToken;
  String? _refreshToken;
  int _sessionVersion = 0;
  String? _accountId;
  String? get accountId => _accountId;
  void identifyAccount(String id) {
    if (_accountId != null && _accountId != id) _sessionVersion++;
    _accountId = id;
  }

  int get sessionVersion => _sessionVersion;
  String get environmentKey => _baseUri.toString();

  /// A short-lived credential snapshot for revocation of the old session.
  /// It shares only the transport; refresh/logout cannot mutate the live login.
  HttpApiClient sessionSnapshot() {
    final snapshot = HttpApiClient(baseUrl: environmentKey, client: _client);
    snapshot._accessToken = _accessToken;
    snapshot._refreshToken = _refreshToken;
    snapshot._accountId = _accountId;
    return snapshot;
  }

  String? get accessToken => _accessToken;
  set accessToken(String? value) {
    if (value != _accessToken) {
      _sessionVersion++;
      _accountId = null;
    }
    _accessToken = value;
  }

  String? get refreshToken => _refreshToken;
  set refreshToken(String? value) {
    if (value != _refreshToken) {
      _sessionVersion++;
      _accountId = null;
    }
    _refreshToken = value;
  }

  Future<void>? _refreshing;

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
  }) async {
    final version = _sessionVersion;
    final response = await _send(
      method,
      path,
      body: body,
      authenticated: authenticated,
      idempotencyKey: idempotencyKey,
    );

    if (authenticated && version != _sessionVersion) {
      throw const ApiException(
        'La session a changé. Reconnecte-toi.',
        statusCode: 401,
      );
    }

    if (response.statusCode == 401 &&
        authenticated &&
        retryAfterRefresh &&
        refreshToken != null) {
      try {
        await _refreshAccessToken();
      } on ApiException catch (error) {
        if (version == _sessionVersion &&
            (error.statusCode == 401 || error.statusCode == 403)) {
          clearTokens();
          onSessionExpired?.call();
          await flushSessionStorage();
        }
        rethrow;
      }
      if (version != _sessionVersion) {
        throw const ApiException('La session a changé.', statusCode: 401);
      }
      return request(
        method,
        path,
        body: body,
        authenticated: authenticated,
        idempotencyKey: idempotencyKey,
        retryAfterRefresh: false,
      );
    }

    if (response.statusCode == 401 &&
        authenticated &&
        version == _sessionVersion) {
      clearTokens();
      onSessionExpired?.call();
      await flushSessionStorage();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response);
    }
    return _decode(response);
  }

  void setTokens(Map<String, dynamic> json, {bool newSession = true}) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    if (access is! String ||
        refresh is! String ||
        access.isEmpty ||
        refresh.isEmpty) {
      throw const ApiException('Réponse d’authentification incomplète.');
    }
    if (newSession) {
      _refreshing = null;
      _sessionVersion++;
      _accountId = null;
    }
    _accessToken = access;
    _refreshToken = refresh;
    _persistToken(refresh);
  }

  void clearTokens() {
    _refreshing = null;
    _sessionVersion++;
    _accountId = null;
    _accessToken = null;
    _refreshToken = null;
    _persistToken(null);
  }

  Future<void> _refreshAccessToken() {
    final running = _refreshing;
    if (running != null) return running;
    final future = _performRefresh();
    _refreshing = future;
    return future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
  }

  Future<void> _performRefresh() async {
    final version = _sessionVersion;
    final current = refreshToken;
    if (current == null) {
      throw const ApiException('Session absente.', statusCode: 401);
    }
    final response = await _send(
      'POST',
      '/auth/refresh',
      body: {'refreshToken': current},
      authenticated: false,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response);
    }
    final payload = _decode(response);
    if (payload is! Map<String, dynamic>) {
      throw const ApiException('Réponse de renouvellement invalide.');
    }
    if (version != _sessionVersion || _refreshToken != current) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
    setTokens(payload, newSession: false);
    try {
      await flushSessionStorage();
    } on SessionPersistenceException {
      if (version == _sessionVersion) {
        clearTokens();
        onSessionExpired?.call();
        await flushSessionStorage();
      }
      rethrow;
    }
    if (version != _sessionVersion) {
      throw const ApiException('La session a changé.', statusCode: 401);
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    required bool authenticated,
    String? idempotencyKey,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (authenticated) {
      final token = accessToken;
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
    try {
      final streamed = await _client
          .send(
            http.Request(method, uri)
              ..headers.addAll(headers)
              ..body = body == null ? '' : jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      return await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException('Le serveur met trop de temps à répondre.');
    } on http.ClientException {
      throw const ApiException(
        'Le serveur est indisponible. Vérifie la connexion.',
      );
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
