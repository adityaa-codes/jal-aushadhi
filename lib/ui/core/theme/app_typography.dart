import 'package:material_ui/material_ui.dart';

/// Typography pairing calm sans headings and body with tabular SpaceMono for numbers and times.
class AppTypography {
  AppTypography._();

  static const List<String> monoFallbacks = [
    'SpaceMono',
    'Space Mono',
    'JetBrains Mono',
    'Roboto Mono',
    'Courier New',
    'monospace',
  ];

  static bool useGoogleFonts = true;

  /// Optional sans font family override (e.g. `'Roboto'` in headless screenshot tools).
  static String? sansFontFamily;

  /// Monospace text style for numbers, metrics, chips, timestamps, and badges.
  static TextStyle mono({
    double fontSize = 13.5,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing = -0.2,
    double? height,
  }) {
    return TextStyle(
      fontFamily: useGoogleFonts ? 'SpaceMono' : 'monospace',
      fontFamilyFallback: monoFallbacks,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  /// Standard sans style for body text and descriptions.
  static TextStyle sans({
    double fontSize = 14.5,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height = 1.4,
  }) {
    return TextStyle(
      fontFamily: sansFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle get displayStat => mono(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      );

  static TextStyle get headlineLarge => sans(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        height: 1.2,
      );

  static TextStyle get headlineMedium => sans(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        height: 1.25,
      );

  static TextStyle get headlineSmall => sans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
      );

  static TextStyle get bodyMedium => sans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySmall => sans(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get labelMono => mono(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get microBadge => mono(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      );
}
