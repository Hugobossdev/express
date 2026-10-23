import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// Only expose languages whose application screens are actually translated.
abstract final class AppLocale {
  static const code = 'fr';
  static const label = 'Français';
  static const locale = Locale(code);
  static const supportedLocales = [locale];
  static const delegates = GlobalMaterialLocalizations.delegates;

  static bool supports(String value) => value == code;
  static String normalize(Object? value) =>
      supports('$value') ? '$value' : code;
}
