import 'fixtures/api_fixtures.dart';

import 'package:miadounou/core/maps/maps_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'fixtures/unavailable_maps_repository.dart';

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
  test(
    'Negative polyline steps stay valid coordinates (web-safe decoding)',
    () {
      // Real 45 m route in Abidjan (west longitudes); the old ~ decoding gave
      // ~42 950° on the web.
      final points = decodePolyline('{bn_@hbpWZ?Cr@');
      expect(points.first.latitude, closeTo(5.3203, 1e-6));
      expect(points.first.longitude, closeTo(-4.01973, 1e-6));
      expect(points.last.longitude, closeTo(-4.01999, 1e-6));
    },
  );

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
  test(
    'Delivery areas are loaded once, read longitude first and skip bad shapes',
    () async {
      var calls = 0;
      final client = HttpApiClient(
        baseUrl: 'http://localhost/api/v1',
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/v1/client/maps/areas');
          return http.Response(
            encodeApiFixture({
              'data': {
                'zonesWithoutArea': 13,
                'areas': [
                  {
                    'zoneIds': ['a'],
                    'geometry': {
                      'type': 'Polygon',
                      'coordinates': [
                        [
                          [-4.0, 5.3],
                          [-3.9, 5.3],
                          [-3.9, 5.4],
                          [-4.0, 5.3],
                        ],
                        [
                          [-3.95, 5.32],
                          [-3.93, 5.32],
                          [-3.93, 5.34],
                          [-3.95, 5.32],
                        ],
                      ],
                    },
                  },
                  {
                    'zoneIds': ['b'],
                    'geometry': {
                      'type': 'MultiPolygon',
                      'coordinates': [
                        [
                          [
                            [-5.0, 6.0],
                            [-4.9, 6.0],
                            [-4.9, 6.1],
                            [-5.0, 6.0],
                          ],
                        ],
                        [
                          [
                            [200, 6.0],
                            [-4.9, 6.0],
                            [-4.9, 6.1],
                            [200, 6.0],
                          ],
                        ],
                      ],
                    },
                  },
                  {
                    'zoneIds': ['c'],
                    'lat': 5.35,
                    'lng': -4.01,
                    'radiusMeters': 1500,
                  },
                  {
                    'zoneIds': ['d'],
                    'lat': 5.35,
                    'lng': -4.01,
                    'radiusMeters': -1,
                  },
                  'invalid',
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
      final repository = HttpMapsRepository(client);
      final areas = await repository.areas();
      expect(areas.polygons.length, 2);
      expect(areas.polygons.first.outer.first.latitude, 5.3);
      expect(areas.polygons.first.outer.first.longitude, -4.0);
      expect(areas.polygons.first.holes.length, 1);
      expect(areas.circles.single.radiusMeters, 1500);
      expect(areas.zonesWithoutArea, 13);
      // Even a skipped malformed shape still marks its zone as needing a pin.
      expect(areas.zoneIds, {'a', 'b', 'c', 'd'});
      await repository.areas();
      expect(calls, 1);
      expect(DeliveryAreas.fromJson('unexpected').isEmpty, isTrue);
      expect((await UnavailableMapsRepository().areas()).isEmpty, isTrue);
    },
  );
}
