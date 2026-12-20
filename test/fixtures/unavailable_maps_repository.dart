import 'package:latlong2/latlong.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

/// Test double: never fakes Google Maps results nor calls paid APIs.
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
