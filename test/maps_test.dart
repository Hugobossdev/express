import 'fixtures/api_fixtures.dart';

import 'package:miadounou/core/maps/maps_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/maps/maps_repository.dart';

void main() {
  test('Only URL-safe keys and region codes can activate Google Maps', () {
    expect(MapsConfig.validApiKey(''), isFalse);
    expect(MapsConfig.validApiKey('AIza&session=x${'a' * 30}'), isFalse);
    expect(MapsConfig.validApiKey('AIza${'a-_9' * 12}'), isTrue);
    expect(MapsConfig.validRegion('CI'), isTrue);
    expect(MapsConfig.validRegion('ci'), isFalse);
    expect(MapsConfig.enabled, isFalse);
  });
  test(
    'Tile and viewport URLs carry the session without breaking the template',
    () {
      expect(
        MapsConfig.tileUrl('a b&c'),
        contains('/v1/2dtiles/{z}/{x}/{y}?session=a+b%26c&key='),
      );
      final uri = MapsConfig.viewportUri(
        's',
        zoom: 14,
        north: 6.2,
        south: 6.1,
        east: 1.3,
        west: 1.2,
      );
      expect(uri.path, '/tile/v1/viewport');
      expect(uri.queryParameters['zoom'], '14');
      expect(uri.queryParameters['west'], '1.2');
    },
  );

  test('Google encoded polylines decode to route coordinates', () {
    final points = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(points.length, 3);
    expect(points.first.latitude, closeTo(38.5, .00001));
    expect(points.last.longitude, closeTo(-126.453, .00001));
  });
  test('Invalid polylines cannot loop indefinitely', () {
    expect(() => decodePolyline('~~~~~~~'), throwsFormatException);
  });
  test('Places session tokens are distinct UUID v4 values', () {
    final a = newMapSearchSession(), b = newMapSearchSession();
    expect(
      a,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(a, isNot(b));
  });
  test('Demo maps cannot fabricate Google Maps results', () async {
    expect(
      UnavailableMapsRepository().search('address', newMapSearchSession()),
      throwsA(anything),
    );
    expect(await UnavailableMapsRepository().route('order'), isNull);
  });
  test('Maps HTTP requests use authenticated Core API and preserve session and coverage contracts', () async {
    final token = newMapSearchSession();
    final client = HttpApiClient(
      baseUrl: 'http://localhost/api/v1',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer test-access');
        expect(request.url.path, '/api/v1/client/maps/autocomplete');
        expect(request.url.queryParameters['input'], 'Rue & maison');
        expect(request.url.queryParameters['sessionToken'], token);
        return http.Response(
          encodeApiFixture({
            'data': {
              'suggestions': [
                {'placeId': 'place', 'text': 'Adresse'},
              ],
            },
          }),
          200,
        );
      }),
    );
    client.setTokens({
      'accessToken': 'test-access',
      'refreshToken': 'test-refresh',
    });
    final places = await HttpMapsRepository(client)
        .search('Rue & maison', token);
    expect(places.single.id, 'place');
  });
  test(
    'Unavailable routes clear the result rather than fabricating a distance',
    () async {
      final client = HttpApiClient(
        baseUrl: 'http://localhost/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/client/maps/orders/order/route');
          return http.Response(
            encodeApiFixture({
              'data': {'available': false, 'reason': 'POSITION_UNAVAILABLE'},
            }),
            200,
          );
        }),
      );
      client.setTokens({
        'accessToken': 'test-access',
        'refreshToken': 'test-refresh',
      });
      expect(await HttpMapsRepository(client).route('order'), isNull);
    },
  );
}
