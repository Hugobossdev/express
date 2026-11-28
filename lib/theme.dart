import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for MIADOUNOU EXPRESS.
/// Light, warm, ivory + coral palette. The app never uses a dark surface theme.
class AppColors {
  /// Orange principal (brief Design 02, #F45116): fills, icons, brand mark and
  /// active states. Not for small text (3.3:1 on cream, 3.5:1 under white).
  static const Color primary = Color(0xFFF45116);

  /// Orange profond of the brief (#D93D12): gradient start of the hero banner
  /// and large white text on it (4.5:1 with white).
  static const Color primaryDeep = Color(0xFFD93D12);

  /// Orange ink: text, links, filled actions and selected states on light
  /// surfaces. Darker than the brief's #D93D12, which falls to 4.3:1 on cream
  /// (5.9:1 with white, 5.5:1 on the cream background).
  static const Color action = Color(0xFFB8360F);

  /// Kept for existing references; now resolves to the accessible ink.
  static const Color primaryDark = action;

  /// Label of a disabled filled action, readable on its pale fill.
  static const Color disabledLabel = Color(0xFF7A4A3F);
  static const Color disabledFill = Color(0xFFF5D8CB);

  /// Crème chaude: app background.
  static const Color background = Color(0xFFFFF7F2);

  /// Blanc cassé: search field, cards and tab bar.
  static const Color white = Color(0xFFFFFEFC);

  /// Pêche pâle: category discs and small tinted surfaces.
  static const Color surfaceSoft = Color(0xFFFFE5D8);
  static const Color text = Color(0xFF24211F);
  static const Color secondaryText = Color(0xFF705D55);
  static const Color border = Color(0xFFF0E2D9);
  static const Color success = Color(0xFF16865D);
  static const Color danger = Color(0xFFC0343F);
  static const Color warning = Color(0xFF8F5D00);
  static const Color ink = Color(0xFF2E2926);

  /// Coral end of the brand gradient (decorative fills only, never text).
  static const Color primaryLight = Color(0xFFFF7A45);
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
      color: AppColors.text.withValues(alpha: 0.08),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
  ];
}

/// Type scale, one role per style (Manrope). Body stays at 15 or more and
/// captions at 12 or more; tracking is tightened on titles and left neutral
/// on running text, where Material's default letter spacing read as airy.
///
/// | Role              | Style          | Size / line |
/// | Hero / display    | displaySmall   | 34 / 1.15   |
/// | Page title        | headlineSmall  | 26 / 1.2    |
/// | Section title     | titleLarge     | 20 / 1.25   |
/// | Card title        | titleMedium    | 17 / 1.3    |
/// | Small title       | titleSmall     | 15 / 1.3    |
/// | Body              | bodyLarge / bodyMedium | 16 / 1.5, 15 / 1.45 |
/// | Caption, helper   | bodySmall      | 13 / 1.4    |
/// | Button            | labelLarge     | 16 / 1.2    |
/// | Label, badge      | labelMedium / labelSmall | 13, 12 |
TextTheme _buildTextTheme() {
  final base = GoogleFonts.manropeTextTheme();
  TextStyle? s(
    TextStyle? b,
    double size,
    double height,
    FontWeight w, [
    double tracking = 0,
  ]) => b?.copyWith(
    fontSize: size,
    height: height,
    fontWeight: w,
    letterSpacing: tracking,
  );
  return base
      .copyWith(
        displayLarge: s(base.displayLarge, 48, 1.1, FontWeight.w600, -1.2),
        displayMedium: s(base.displayMedium, 40, 1.1, FontWeight.w600, -1),
        displaySmall: s(base.displaySmall, 34, 1.15, FontWeight.w600, -0.8),
        headlineLarge: s(base.headlineLarge, 30, 1.2, FontWeight.w600, -0.6),
        headlineMedium: s(base.headlineMedium, 28, 1.2, FontWeight.w600, -0.6),
        headlineSmall: s(base.headlineSmall, 26, 1.2, FontWeight.w600, -0.5),
        titleLarge: s(base.titleLarge, 20, 1.25, FontWeight.w600, -0.3),
        titleMedium: s(base.titleMedium, 17, 1.3, FontWeight.w600),
        titleSmall: s(base.titleSmall, 15, 1.3, FontWeight.w600),
        bodyLarge: s(base.bodyLarge, 16, 1.5, FontWeight.w500),
        bodyMedium: s(base.bodyMedium, 15, 1.45, FontWeight.w500),
        bodySmall: s(base.bodySmall, 13, 1.4, FontWeight.w500),
        labelLarge: s(base.labelLarge, 16, 1.2, FontWeight.w600),
        labelMedium: s(base.labelMedium, 13, 1.25, FontWeight.w600),
        labelSmall: s(base.labelSmall, 12, 1.25, FontWeight.w600, 0.1),
      )
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);
}

/// Shared shape of every button: a pill, like the home banner's
/// « Commander » (Design 02 keeps one curve for every action).
const _controlShape = StadiumBorder();

/// Selected controls use the coral ink; unselected outlines stay readable.
final _selectionColor = WidgetStateProperty.resolveWith<Color>(
  (states) => states.contains(WidgetState.disabled)
      ? AppColors.border
      : states.contains(WidgetState.selected)
      ? AppColors.action
      : AppColors.secondaryText,
);

/// iOS and macOS: no ink ripple on touch and system-like sheets (HIG); the
/// brand colours, type and light appearance stay the same on both systems.
bool get _apple =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

final ThemeData lightTheme = ThemeData(
  useMaterial3: true,
  splashFactory: _apple ? NoSplash.splashFactory : null,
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
    // Null: Flutter centres the title on iOS and keeps it leading on
    // Android.
    centerTitle: null,
    titleTextStyle: GoogleFonts.manrope(
      fontSize: 18,
      fontWeight: FontWeight.w600,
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
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    ),
    secondaryLabelStyle: GoogleFonts.manrope(
      fontWeight: FontWeight.w600,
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
      shadowColor: Colors.transparent,
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w600),
      shape: _controlShape,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.text,
      minimumSize: const Size.fromHeight(54),
      side: const BorderSide(color: AppColors.border, width: 1.2),
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w600),
      shape: _controlShape,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.action,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.disabledFill,
      disabledForegroundColor: AppColors.disabledLabel,
      minimumSize: const Size.fromHeight(54),
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w600),
      shape: _controlShape,
    ),
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: AppColors.action,
      // A text-only action still gets a 44 pt touch target.
      minimumSize: const Size(44, 44),
      textStyle: GoogleFonts.manrope(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
  iconButtonTheme: IconButtonThemeData(
    style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
  ),
  iconTheme: const IconThemeData(color: AppColors.text, size: 22),
  radioTheme: RadioThemeData(fillColor: _selectionColor),
  checkboxTheme: CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? AppColors.action
          : Colors.transparent,
    ),
    side: const BorderSide(color: AppColors.secondaryText, width: 1.6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Colors.white
          : AppColors.secondaryText,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? AppColors.action
          : AppColors.surfaceSoft,
    ),
    trackOutlineColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Colors.transparent
          : AppColors.border,
    ),
  ),
  listTileTheme: const ListTileThemeData(
    iconColor: AppColors.action,
    contentPadding: EdgeInsets.symmetric(horizontal: AppSpacing.m),
    minVerticalPadding: 12,
  ),
  popupMenuTheme: PopupMenuThemeData(
    color: AppColors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 3,
    shadowColor: AppColors.text.withValues(alpha: 0.12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    textStyle: GoogleFonts.manrope(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
    ),
  ),
  datePickerTheme: const DatePickerThemeData(
    backgroundColor: AppColors.white,
    surfaceTintColor: Colors.transparent,
    headerBackgroundColor: AppColors.surfaceSoft,
    headerForegroundColor: AppColors.text,
  ),
  timePickerTheme: const TimePickerThemeData(
    backgroundColor: AppColors.white,
    dialBackgroundColor: AppColors.surfaceSoft,
    hourMinuteColor: AppColors.surfaceSoft,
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
    // Coral only while the field is being edited; at rest the label stays
    // secondary, and an invalid field says so in red.
    floatingLabelStyle: WidgetStateTextStyle.resolveWith(
      (states) => GoogleFonts.manrope(
        color: states.contains(WidgetState.error)
            ? AppColors.danger
            : states.contains(WidgetState.focused)
            ? AppColors.action
            : AppColors.secondaryText,
        fontWeight: FontWeight.w600,
      ),
    ),
    helperStyle: GoogleFonts.manrope(
      fontSize: 13,
      color: AppColors.secondaryText,
      fontWeight: FontWeight.w500,
    ),
    errorStyle: GoogleFonts.manrope(
      fontSize: 13,
      color: AppColors.danger,
      fontWeight: FontWeight.w600,
    ),
    prefixIconColor: AppColors.secondaryText,
    suffixIconColor: AppColors.secondaryText,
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
  // iOS sheets: the system grabber (36 x 5, grey) and a larger top curve.
  bottomSheetTheme: BottomSheetThemeData(
    backgroundColor: AppColors.white,
    surfaceTintColor: Colors.transparent,
    showDragHandle: true,
    dragHandleColor: _apple ? const Color(0xFFC7C7CC) : AppColors.border,
    dragHandleSize: _apple ? const Size(36, 5) : null,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(_apple ? AppRadius.lg + 4 : AppRadius.lg),
      ),
    ),
  ),
  dialogTheme: DialogThemeData(
    backgroundColor: AppColors.white,
    surfaceTintColor: Colors.transparent,
    titleTextStyle: GoogleFonts.manrope(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: AppColors.text,
      letterSpacing: -0.3,
    ),
    contentTextStyle: GoogleFonts.manrope(
      fontSize: 15,
      height: 1.45,
      fontWeight: FontWeight.w500,
      color: AppColors.secondaryText,
    ),
    actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
