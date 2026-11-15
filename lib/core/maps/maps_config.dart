import '../config/app_environment.dart';

/// Google Map Tiles API settings. The key ships in the app: restrict it in
/// Google Cloud (Map Tiles API only, by application/referrer).
class MapsConfig {
  static const apiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  static const tilesBaseUrl = String.fromEnvironment(
    'GOOGLE_MAPS_TILES_BASE_URL',
  );
  static const region = String.fromEnvironment('GOOGLE_MAPS_REGION');
  static const attributionUrl = String.fromEnvironment(
    'GOOGLE_MAPS_ATTRIBUTION_URL',
  );
  static bool validApiKey(String key) =>
      RegExp(r'^[A-Za-z0-9_-]{30,}$').hasMatch(key);
  static bool validRegion(String value) =>
      RegExp(r'^[A-Z]{2}$').hasMatch(value);
  static bool get enabled =>
      validApiKey(apiKey) &&
      validRegion(region) &&
      AppEnvironment.isHttpUrl(tilesBaseUrl) &&
      AppEnvironment.isHttpUrl(attributionUrl);
  static String get _base => tilesBaseUrl.replaceFirst(RegExp(r'/+$'), '');
  static Uri get sessionUri =>
      Uri.parse('$_base/v1/createSession')
          .replace(queryParameters: {'key': apiKey});
  static String tileUrl(String session) =>
      '$_base/v1/2dtiles/{z}/{x}/{y}?session=${Uri.encodeQueryComponent(session)}&key=$apiKey';
  static Uri viewportUri(
    String session, {
    required int zoom,
    required double north,
    required double south,
    required double east,
    required double west,
  }) => Uri.parse('$_base/tile/v1/viewport').replace(
    queryParameters: {
      'session': session,
      'key': apiKey,
      'zoom': '$zoom',
      'north': '$north',
      'south': '$south',
      'east': '$east',
      'west': '$west',
    },
  );
}
