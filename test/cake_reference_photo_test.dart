import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/features/builder/cake_quotes_page.dart';

http.Response ok(Object? value, [int status = 200]) => http.Response(
  jsonEncode({'data': value}),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

const png = [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13];
const fileId = '44444444-4444-4444-8444-444444444444';

void main() {
  test(
    'a cake photo goes straight to storage, then is verified by the API',
    () async {
      final calls = <String>[];
      late http.Request put;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((r) async {
          calls.add('${r.method} ${r.url.host}${r.url.path}');
          if (r.url.path.endsWith('/upload-url')) {
            expect(jsonDecode(r.body), {
              'mimeType': 'image/png',
              'size': png.length,
            });
            return ok({
              'fileId': fileId,
              'uploadUrl':
                  'https://storage.example.test/bucket/key?signature=x',
              'headers': {'Content-Type': 'image/png'},
            }, 201);
          }
          if (r.url.host == 'storage.example.test') {
            put = r;
            return http.Response('', 200);
          }
          return ok({'id': fileId, 'kind': 'CAKE_REFERENCE'}, 201);
        }),
      )..setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});

      expect(await api.uploadCustomerPhoto(png), fileId);
      expect(calls, [
        'POST api.example.test/api/v1/client/files/upload-url',
        'PUT storage.example.test/bucket/key',
        'POST api.example.test/api/v1/client/files/$fileId/complete',
      ]);
      expect(put.bodyBytes, png);
      expect(put.headers['Content-Type'], 'image/png');
      // The API token never leaves for the storage host.
      expect(put.headers['Authorization'], isNull);
    },
  );

  test('only JPEG or PNG, read from the bytes, is accepted', () async {
    var calls = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((_) async {
        calls++;
        return ok({});
      }),
    )..setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
    expect(HttpApiClient.photoMimeType([255, 216, 255, 224]), 'image/jpeg');
    expect(HttpApiClient.photoMimeType(png), 'image/png');
    expect(HttpApiClient.photoMimeType(utf8.encode('%PDF-1.7')), isNull);
    await expectLater(
      api.uploadCustomerPhoto(utf8.encode('%PDF-1.7')),
      throwsA(isA<ApiException>()),
    );
    expect(calls, 0);
  });

  testWidgets('the cake request offers a photo instead of a web link', (
    tester,
  ) async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(
        (r) async => ok(
          r.url.path.endsWith('/cake')
              ? {
                  'id': 'cake',
                  'name': 'Gâteau',
                  'available': true,
                  'prepMinutes': 60,
                  'modifierGroups': [],
                  'metadata': {
                    'cakeBuilder': {
                      'minimumLeadHours': 48,
                      'maximumAdvanceDays': 7,
                    },
                  },
                  'variants': [],
                }
              : [],
        ),
      ),
    )..setTokens({'accessToken': 'access', 'refreshToken': 'refresh'});
    await tester.pumpWidget(
      MaterialApp(
        home: CakeRequestPage(api: api, initialProductId: 'cake'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Ajouter une photo'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Photo de référence (facultatif)'), findsOneWidget);
    expect(find.text('Image de référence'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
