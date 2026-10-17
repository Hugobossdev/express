class MapsConfig {
  static const publicToken = String.fromEnvironment('MAPBOX_PUBLIC_TOKEN');
  static const style = String.fromEnvironment('MAPBOX_STYLE',
      defaultValue: 'mapbox/streets-v12');
  static bool validPublicToken(String token) =>
      RegExp(r'^pk\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$').hasMatch(token);
  static bool validStyle(String value) =>
      RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+$').hasMatch(value);
  static bool get enabled => validPublicToken(publicToken) && validStyle(style);
  static String get tileUrl =>
      'https://api.mapbox.com/styles/v1/$style/tiles/256/{z}/{x}/{y}@2x?access_token=$publicToken';
}
