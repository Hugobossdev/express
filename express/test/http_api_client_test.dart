import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

void main() {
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
