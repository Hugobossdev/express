import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens for MIADOUNOU EXPRESS.
/// Palette « orange vif » of the 3 December 2026 brief (client app only):
/// cream background, white cards, vivid orange actions. Always light.
///
/// Two of the brief's colours cannot carry small text at 4.5:1, so each has
/// a readable twin: `primary` (#FF6500, 2.9:1 under white) fills and draws,
/// `action` writes; `muted` (#817B79, 3.8:1 on cream) is for icons and
/// decoration, `secondaryText` for helper text.
class AppColors {
  /// Orange principal (#FF6500): fills, icons, brand mark, cart disc,
  /// progress and active favourites. Never under small white text.
  static const Color primary = Color(0xFFFF6500);

  /// Orange profond (#E94B00): filled buttons (bold 16 px white label,
  /// 3.8:1, large-text rule) and gradient start under large white text.
  static const Color primaryDeep = Color(0xFFE94B00);

  /// Orange ink: small text, links, selected chips and the active tab
  /// (5.8:1 with white, 5.3:1 on cream, 4.8:1 on peach).
  static const Color action = Color(0xFFB83A00);

  /// Rouge du logo (#DC0217): the brand name beside the mark only
  /// (4.7:1 on cream).
  static const Color brandRed = Color(0xFFDC0217);

  /// Kept for existing references; resolves to the accessible ink.
  static const Color primaryDark = action;

  /// Label of a disabled filled action, readable on its pale fill (5.5:1).
  static const Color disabledLabel = Color(0xFF7A4A3F);
  static const Color disabledFill = Color(0xFFFFD9C2);

  /// Crème (#FFF3EA): app background.
  static const Color background = Color(0xFFFFF3EA);

  /// Blanc (#FFFFFF): cards, fields, sheets and the tab bar.
  static const Color white = Color(0xFFFFFFFF);

  /// Pêche: category discs, active tab pill and small tinted surfaces.
  static const Color surfaceSoft = Color(0xFFFFE7D6);

  /// Noir doux (#202020): titles, dish names and prices.
  static const Color text = Color(0xFF202020);

  /// Helper text: the brief's grey darkened to 5.3:1 on cream.
  static const Color secondaryText = Color(0xFF6B6563);

  /// Gris secondaire of the brief (#817B79): icons and decoration only.
  static const Color muted = Color(0xFF817B79);

  /// Bordures (#F2DED3).
  static const Color border = Color(0xFFF2DED3);
  static const Color success = Color(0xFF16865D);
  static const Color danger = Color(0xFFC0343F);
  static const Color warning = Color(0xFF8F5D00);

  /// Snackbar background.
  static const Color ink = Color(0xFF202020);

  /// Orange lumineux (#FF8A00): light end of the brand gradient
  /// (decorative fills only, never text).
  static const Color primaryLight = Color(0xFFFF8A00);

  /// The brand gradient: banner, loyalty card and confirmation hero.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primaryDeep, primary, primaryLight],
    stops: [0, 0.6, 1],
  );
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
  static const double xl = 24;
  static const double pill = 999;
}

class AppShadows {
  static List<BoxShadow> get soft => [
    BoxShadow(
      color: AppColors.text.withValues(alpha: 0.05),
      blurRadius: 16,
      offset: const Offset(0, 4),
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
        headlineSmall: s(base.headlineSmall, 26, 1.2, FontWeight.w600, -0.6),
        titleLarge: s(base.titleLarge, 20, 1.25, FontWeight.w600, -0.4),
        titleMedium: s(base.titleMedium, 17, 1.3, FontWeight.w600),
        titleSmall: s(base.titleSmall, 15, 1.3, FontWeight.w600),
        bodyLarge: s(base.bodyLarge, 16, 1.5, FontWeight.w500),
        bodyMedium: s(base.bodyMedium, 15, 1.45, FontWeight.w500),
        bodySmall: s(base.bodySmall, 13, 1.4, FontWeight.w500),
        labelLarge: s(base.labelLarge, 16, 1.2, FontWeight.w700),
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
      ? AppColors.primaryDeep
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
    // Bold white label on deep orange: large text (3.8:1 >= 3:1).
    selectedColor: AppColors.primaryDeep,
    side: const BorderSide(color: AppColors.border),
    labelStyle: GoogleFonts.manrope(
      fontWeight: FontWeight.w600,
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
      backgroundColor: AppColors.primaryDeep,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.disabledFill,
      disabledForegroundColor: AppColors.disabledLabel,
      minimumSize: const Size.fromHeight(54),
      elevation: 0,
      shadowColor: Colors.transparent,
      // Bold: the white label on #E94B00 is large text (3.8:1 >= 3:1).
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w700),
      shape: _controlShape,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.text,
      minimumSize: const Size.fromHeight(54),
      side: const BorderSide(color: AppColors.border, width: 1.2),
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w700),
      shape: _controlShape,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: AppColors.primaryDeep,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.disabledFill,
      disabledForegroundColor: AppColors.disabledLabel,
      minimumSize: const Size.fromHeight(54),
      // Bold: the white label on #E94B00 is large text (3.8:1 >= 3:1).
      textStyle: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.w700),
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
          ? AppColors.primaryDeep
          : Colors.transparent,
    ),
    side: const BorderSide(color: AppColors.secondaryText, width: 1.6),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Colors.white
          : AppColors.secondaryText,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? AppColors.primaryDeep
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
        top: Radius.circular(_apple ? AppRadius.xl : AppRadius.lg),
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
