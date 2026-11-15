import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for MIADOUNOU EXPRESS.
/// Light, warm, ivory + coral palette. The app never uses a dark surface theme.
class AppColors {
  /// Brand coral: fills, icons and illustrations. Not for text on light
  /// backgrounds and not under white text (3.2:1).
  static const Color primary = Color(0xFFF45D3B);

  /// Coral ink: text, links, filled actions and selected states on light
  /// surfaces (6.4:1 with white, 6.0:1 on the ivory background).
  static const Color action = Color(0xFFAD351E);

  /// Kept for existing references; now resolves to the accessible ink.
  static const Color primaryDark = action;

  /// Label of a disabled filled action, readable on its pale fill.
  static const Color disabledLabel = Color(0xFF7A4A3F);
  static const Color disabledFill = Color(0xFFF2D5CC);
  static const Color background = Color(0xFFFFF9F5);
  static const Color white = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFFFF1E8);
  static const Color text = Color(0xFF1D2430);
  static const Color secondaryText = Color(0xFF667085);
  static const Color border = Color(0xFFE8E6E1);
  static const Color success = Color(0xFF16865D);
  static const Color danger = Color(0xFFC0343F);
  static const Color warning = Color(0xFF8F5D00);
  static const Color ink = Color(0xFF26303F);

  /// Light end of the brand gradient (decorative fills only, never text).
  static const Color primaryLight = Color(0xFFFF8A5B);
}

/// 8px spacing grid
class AppSpacing {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 16;
  static const double l = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

class AppRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double pill = 999;
}

class AppShadows {
  static List<BoxShadow> get soft => [
    BoxShadow(
      color: AppColors.text.withValues(alpha: 0.05),
      blurRadius: 18,
      offset: const Offset(0, 8),
    ),
  ];
  static List<BoxShadow> get raised => [
    BoxShadow(
      color: AppColors.text.withValues(alpha: 0.10),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];
}

TextTheme _buildTextTheme() {
  final base = GoogleFonts.manropeTextTheme();
  return base
      .copyWith(
        displaySmall: base.displaySmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
        ),
        headlineMedium: base.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        headlineSmall: base.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: base.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
        titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        bodyLarge: base.bodyLarge?.copyWith(height: 1.45),
        bodyMedium: base.bodyMedium?.copyWith(height: 1.45),
        bodySmall: base.bodySmall?.copyWith(height: 1.4),
        labelLarge: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      )
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);
}

final ThemeData lightTheme = ThemeData(
  useMaterial3: true,
  scaffoldBackgroundColor: AppColors.background,
  colorScheme: const ColorScheme.light(
    primary: AppColors.action,
    onPrimary: Colors.white,
    secondary: AppColors.ink,
    onSecondary: Colors.white,
    surface: AppColors.white,
    onSurface: AppColors.text,
    surfaceContainerHighest: AppColors.surfaceSoft,
    error: AppColors.danger,
    outline: AppColors.border,
  ),
  textTheme: _buildTextTheme(),
  appBarTheme: AppBarTheme(
    backgroundColor: AppColors.background,
    surfaceTintColor: Colors.transparent,
    foregroundColor: AppColors.text,
    elevation: 0,
    centerTitle: false,
    titleTextStyle: GoogleFonts.manrope(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: AppColors.text,
      letterSpacing: -0.3,
    ),
  ),
  cardTheme: CardThemeData(
    color: AppColors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
  ),
  dividerTheme: const DividerThemeData(
    color: AppColors.border,
    thickness: 1,
    space: 1,
  ),
  chipTheme: ChipThemeData(
    backgroundColor: AppColors.white,
    selectedColor: AppColors.action,
    side: const BorderSide(color: AppColors.border),
    labelStyle: GoogleFonts.manrope(
      fontWeight: FontWeight.w700,
      color: AppColors.text,
    ),
    secondaryLabelStyle: GoogleFonts.manrope(
      fontWeight: FontWeight.w700,
      color: Colors.white,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ),
  elevatedButtonTheme: ElevatedButtonThemeData(
    style: ElevatedButton.styleFrom(
      backgroundColor: AppColors.action,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.disabledFill,
      disabledForegroundColor: AppColors.disabledLabel,
      minimumSize: const Size.fromHeight(54),
      elevation: 0,
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w800),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.text,
      minimumSize: const Size.fromHeight(50),
      side: const BorderSide(color: AppColors.border),
      textStyle: GoogleFonts.manrope(fontSize: 15, fontWeight: FontWeight.w700),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: AppColors.action,
      textStyle: GoogleFonts.manrope(fontSize: 14, fontWeight: FontWeight.w800),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: AppColors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    hintStyle: GoogleFonts.manrope(
      color: AppColors.secondaryText,
      fontWeight: FontWeight.w500,
    ),
    labelStyle: GoogleFonts.manrope(
      color: AppColors.secondaryText,
      fontWeight: FontWeight.w600,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.action, width: 1.6),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.danger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(
    backgroundColor: AppColors.white,
    surfaceTintColor: Colors.transparent,
    showDragHandle: true,
    dragHandleColor: AppColors.border,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: AppColors.white,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
    ),
  ),
  snackBarTheme: SnackBarThemeData(
    backgroundColor: AppColors.ink,
    contentTextStyle: GoogleFonts.manrope(
      color: Colors.white,
      fontWeight: FontWeight.w600,
    ),
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
  ),
  progressIndicatorTheme: const ProgressIndicatorThemeData(
    color: AppColors.primary,
  ),
);

/// The product requirement is an always-light interface.
final ThemeData darkTheme = lightTheme;
