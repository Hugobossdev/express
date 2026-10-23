import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

void main() {
  test(
    'API namespaces cannot contain embedded credentials or query tokens',
    () {
      for (final url in [
        'https://example:example@api.example.test/api/v1',
        'https://api.example.test/api/v1?token=example',
        'https://api.example.test/api/v1#example',
      ]) {
        expect(() => HttpApiClient(baseUrl: url), throwsFormatException);
      }
    },
  );
  test(
    'late refresh cannot restore tokens after logout or replace a new session',
    () async {
      for (final replaceSession in [false, true]) {
        final started = Completer<void>();
        final refresh = Completer<http.Response>();
        final api = HttpApiClient(
          baseUrl: 'https://api.example.test/api/v1',
          client: MockClient((request) async {
            if (request.url.path.endsWith('/auth/refresh')) {
              started.complete();
              return refresh.future;
            }
            return http.Response('{}', 401);
          }),
        );
        api.setTokens({'accessToken': 'old', 'refreshToken': 'old-refresh'});
        final response = expectLater(
          api.get('/me', authenticated: true),
          throwsA(isA<ApiException>()),
        );
        await started.future;
        api.clearTokens();
        if (replaceSession)
          api.setTokens({
            'accessToken': 'new-user',
            'refreshToken': 'new-user-refresh',
          });
        refresh.complete(
          http.Response(
            jsonEncode({
              'data': {'accessToken': 'stale', 'refreshToken': 'stale-refresh'},
            }),
            200,
          ),
        );
        await response;
        expect(api.accessToken, replaceSession ? 'new-user' : isNull);
        expect(api.refreshToken, replaceSession ? 'new-user-refresh' : isNull);
      }
    },
  );

  test('ordinary refresh preserves the session generation for pending checkout writes', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return http.Response(
            jsonEncode({
              'data': {
                'accessToken': 'rotated',
                'refreshToken': 'rotated-refresh',
              },
            }),
            200,
          );
        }
        return request.headers['Authorization'] == 'Bearer rotated'
            ? http.Response(
                jsonEncode({
                  'data': {'id': 'owner'},
                }),
                200,
              )
            : http.Response('{}', 401);
      }),
    );
    api.setTokens({'accessToken': 'old', 'refreshToken': 'refresh'});
    final version = api.sessionVersion;
    await api.get('/me', authenticated: true);
    expect(api.sessionVersion, version);
    expect(api.accessToken, 'rotated');
  });
  test('A response body stream failure becomes a readable API error', () async {
    final api = HttpApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient.streaming(
        (request, _) async => http.StreamedResponse(
          Stream<List<int>>.error(http.ClientException('connection reset')),
          200,
        ),
      ),
    );
    await expectLater(
      api.get('/public/catalog'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('indisponible'),
        ),
      ),
    );
  });
}
