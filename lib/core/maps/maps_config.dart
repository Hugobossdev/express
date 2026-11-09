import '../config/app_environment.dart';

class MapsConfig {
  static const publicToken = String.fromEnvironment('MAPBOX_PUBLIC_TOKEN');
  static const style = String.fromEnvironment('MAPBOX_STYLE');
  static const apiBaseUrl = String.fromEnvironment('MAPBOX_API_BASE_URL');
  static const attributionUrl = String.fromEnvironment(
    'MAPBOX_ATTRIBUTION_URL',
  );
  static const openStreetMapAttributionUrl = String.fromEnvironment(
    'OPENSTREETMAP_ATTRIBUTION_URL',
  );
  static bool validPublicToken(String token) =>
      RegExp(r'^pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$').hasMatch(token);
  static bool validStyle(String value) =>
      RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+$').hasMatch(value);
  static bool get enabled =>
      validPublicToken(publicToken) &&
      validStyle(style) &&
      AppEnvironment.isHttpUrl(apiBaseUrl) &&
      AppEnvironment.isHttpUrl(attributionUrl) &&
      AppEnvironment.isHttpUrl(openStreetMapAttributionUrl);
  static String get tileUrl =>
      '${apiBaseUrl.replaceFirst(RegExp(r"/+$"), "")}/styles/v1/$style/tiles/256/{z}/{x}/{y}@2x?access_token=${Uri.encodeQueryComponent(publicToken)}';
}
