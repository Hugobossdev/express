import 'dart:math';

import 'package:latlong2/latlong.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

class MapPlace {
  final LatLng point;
  final String address;
  final String city;
  final String district;
  const MapPlace(this.point, this.address, this.city, this.district);
  factory MapPlace.fromJson(Map<String, dynamic> json) => MapPlace(
    LatLng((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble()),
    json['formattedAddress'] as String? ?? '',
    json['city'] as String? ?? '',
    json['district'] as String? ?? '',
  );
}

class PlaceSuggestion {
  final String id;
  final String text;
  const PlaceSuggestion(this.id, this.text);
}

class MapCoverage {
  final bool configured;
  final List<String> zoneIds;
  const MapCoverage(this.configured, this.zoneIds);
}

class DeliveryRoute {
  final List<LatLng> points;
  final int distanceMeters;
  final int durationSeconds;
  final DateTime computedAt;
  const DeliveryRoute(
    this.points,
    this.distanceMeters,
    this.durationSeconds,
    this.computedAt,
  );
}

abstract class MapsRepository {
  Future<List<PlaceSuggestion>> search(String input, String token);
  Future<MapPlace> place(String id, String token);
  Future<MapPlace> reverse(LatLng point);
  Future<MapCoverage> coverage(LatLng point);
  Future<DeliveryRoute?> route(String orderId);
}

class HttpMapsRepository implements MapsRepository {
  final HttpApiClient api;
  HttpMapsRepository(this.api);
  Future<dynamic> _get(String path, Map<String, String> query) => api.get(
    '/client/maps/$path?${Uri(queryParameters: query).query}',
    authenticated: true,
  );
  @override
  Future<List<PlaceSuggestion>> search(String input, String token) async {
    final data = await _get('autocomplete', {
      'input': input,
      'sessionToken': token,
    });
    return (data['suggestions'] as List)
        .map(
          (s) => PlaceSuggestion(s['placeId'] as String, s['text'] as String),
        )
        .toList();
  }

  @override
  Future<MapPlace> place(String id, String token) async => MapPlace.fromJson(
    Map<String, dynamic>.from(
      await _get('place', {'placeId': id, 'sessionToken': token}),
    ),
  );
  @override
  Future<MapPlace> reverse(LatLng point) async => MapPlace.fromJson(
    Map<String, dynamic>.from(
      await _get('reverse', {
        'lat': '${point.latitude}',
        'lng': '${point.longitude}',
      }),
    ),
  );
  @override
  Future<MapCoverage> coverage(LatLng point) async {
    final data = await _get('coverage', {
      'lat': '${point.latitude}',
      'lng': '${point.longitude}',
    });
    return MapCoverage(
      data['configured'] == true,
      (data['zones'] as List).map((z) => z['id'] as String).toList(),
    );
  }

  @override
  Future<DeliveryRoute?> route(String orderId) async {
    final data = await _get('orders/${Uri.encodeComponent(orderId)}/route', {});
    if (data['available'] != true) return null;
    return DeliveryRoute(
      decodePolyline(data['encodedPolyline'] as String),
      (data['distanceMeters'] as num).toInt(),
      (data['durationSeconds'] as num).toInt(),
      DateTime.parse(data['computedAt'] as String),
    );
  }
}

// Explicit demo fallback: never fake Google Maps results or call paid APIs in demo mode.
class UnavailableMapsRepository implements MapsRepository {
  Never _unavailable() => throw const ApiException(
    'Recherche Google Maps indisponible en mode démonstration.',
  );
  @override
  Future<List<PlaceSuggestion>> search(String input, String token) async =>
      _unavailable();
  @override
  Future<MapPlace> place(String id, String token) async => _unavailable();
  @override
  Future<MapPlace> reverse(LatLng point) async => _unavailable();
  @override
  Future<MapCoverage> coverage(LatLng point) async =>
      const MapCoverage(false, []);
  @override
  Future<DeliveryRoute?> route(String orderId) async => null;
}

String newMapSearchSession() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

List<LatLng> decodePolyline(String encoded) {
  final points = <LatLng>[];
  var index = 0, lat = 0, lng = 0;
  int read() {
    var result = 0, shift = 0, b = 0;
    do {
      if (index >= encoded.length || shift > 30) {
        throw const FormatException('Itinéraire invalide');
      }
      b = encoded.codeUnitAt(index++) - 63;
      if (b < 0 || b > 63) throw const FormatException('Itinéraire invalide');
      result |= (b & 31) << shift;
      shift += 5;
    } while (b >= 32);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += read();
    lng += read();
    points.add(LatLng(lat / 1e5, lng / 1e5));
  }
  return points;
}
