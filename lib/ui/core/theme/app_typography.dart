import 'package:material_ui/material_ui.dart';

/// Typography styles with strict lowercase aesthetic and monospace accents; inherits theme color when omitted.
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
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle get displayStat => mono(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      );

  static TextStyle get headlineLarge => mono(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      );

  static TextStyle get headlineMedium => mono(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      );

  static TextStyle get headlineSmall => mono(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      );

  static TextStyle get bodyMedium => sans(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get bodySmall => sans(
        fontSize: 13,
        fontWeight: FontWeight.w400,
      );

  static TextStyle get labelMono => mono(
        fontSize: 13,
        fontWeight: FontWeight.w500,
      );

  static TextStyle get microBadge => mono(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
      );
}
