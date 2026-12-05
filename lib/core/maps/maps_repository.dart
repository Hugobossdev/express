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

/// Outer ring and holes of one delivery polygon.
typedef AreaPolygon = ({List<LatLng> outer, List<List<LatLng>> holes});
typedef AreaCircle = ({LatLng center, double radiusMeters});

/// Served delivery perimeters, for display only: the server decides coverage.
class DeliveryAreas {
  final List<AreaPolygon> polygons;
  final List<AreaCircle> circles;

  /// Served zones that have no perimeter and therefore cannot be drawn.
  final int zonesWithoutArea;

  /// Zones with a perimeter: the server refuses an address there without a pin.
  final Set<String> zoneIds;
  const DeliveryAreas(
    this.polygons,
    this.circles,
    this.zonesWithoutArea, [
    this.zoneIds = const {},
  ]);
  static const empty = DeliveryAreas([], [], 0);
  bool get isEmpty => polygons.isEmpty && circles.isEmpty;
  List<LatLng> get points => [
    for (final p in polygons) ...p.outer,
    for (final c in circles) c.center,
  ];

  /// Malformed shapes are skipped rather than failing the whole map.
  factory DeliveryAreas.fromJson(Object? json) {
    final data = json is Map ? json : const {};
    final polygons = <AreaPolygon>[];
    final circles = <AreaCircle>[];
    // GeoJSON positions are longitude first.
    List<LatLng>? ring(Object? raw) {
      if (raw is! List || raw.length < 4 || raw.length > 20000) return null;
      final points = <LatLng>[];
      for (final p in raw) {
        if (p is! List || p.length < 2 || p[0] is! num || p[1] is! num) {
          return null;
        }
        final lng = (p[0] as num).toDouble(), lat = (p[1] as num).toDouble();
        if (!lat.isFinite ||
            !lng.isFinite ||
            lat.abs() > 90 ||
            lng.abs() > 180) {
          return null;
        }
        points.add(LatLng(lat, lng));
      }
      return points;
    }

    void polygon(Object? rings) {
      if (rings is! List || rings.isEmpty) return;
      final parsed = rings.map(ring).toList();
      if (parsed.contains(null)) return;
      polygons.add((
        outer: parsed.first!,
        holes: parsed.skip(1).map((r) => r!).toList(),
      ));
    }

    final zoneIds = <String>{};
    final areas = data['areas'];
    for (final area in areas is List ? areas : const []) {
      if (area is! Map) continue;
      final ids = area['zoneIds'];
      if (ids is List) zoneIds.addAll(ids.whereType<String>());
      final geometry = area['geometry'];
      if (geometry is Map) {
        final coordinates = geometry['coordinates'];
        if (geometry['type'] == 'Polygon') {
          polygon(coordinates);
        } else if (geometry['type'] == 'MultiPolygon' && coordinates is List) {
          coordinates.forEach(polygon);
        }
        continue;
      }
      final lat = area['lat'], lng = area['lng'], radius = area['radiusMeters'];
      if (lat is num &&
          lng is num &&
          radius is num &&
          lat.abs() <= 90 &&
          lng.abs() <= 180 &&
          radius > 0 &&
          radius <= 500000) {
        circles.add((
          center: LatLng(lat.toDouble(), lng.toDouble()),
          radiusMeters: radius.toDouble(),
        ));
      }
    }
    final without = data['zonesWithoutArea'];
    return DeliveryAreas(
      polygons,
      circles,
      without is int && without > 0 ? without : 0,
      zoneIds,
    );
  }
}

abstract class MapsRepository {
  /// Perimeters of served zones; empty when unknown or unavailable.
  Future<DeliveryAreas> areas() async => DeliveryAreas.empty;
  Future<List<PlaceSuggestion>> search(String input, String token);
  Future<MapPlace> place(String id, String token);
  Future<MapPlace> reverse(LatLng point);
  Future<MapCoverage> coverage(LatLng point);
  Future<DeliveryRoute?> route(String orderId);
}

class HttpMapsRepository implements MapsRepository {
  final HttpApiClient api;
  HttpMapsRepository(this.api);
  Future<DeliveryAreas>? _areas;

  /// Loaded once per session; a failure is not cached.
  @override
  Future<DeliveryAreas> areas() => _areas ??= _get('areas', {})
      .then(DeliveryAreas.fromJson)
      .catchError((Object error) {
        _areas = null;
        throw error;
      });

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
  @override
  Future<DeliveryAreas> areas() async => DeliveryAreas.empty;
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
    // Not ~(result >> 1): on the web, Dart bitwise operators are unsigned
    // 32-bit, so ~ turned every negative step into ~42 950° and broke the map.
    return (result & 1) != 0 ? -(result >> 1) - 1 : result >> 1;
  }

  while (index < encoded.length) {
    lat += read();
    lng += read();
    points.add(LatLng(lat / 1e5, lng / 1e5));
  }
  return points;
}
