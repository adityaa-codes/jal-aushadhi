import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// typography styles with strict lowercase aesthetic and monospace accents
class AppTypography {
  AppTypography._();

  static const List<String> monoFallbacks = [
    'Space Mono',
    'JetBrains Mono',
    'Roboto Mono',
    'Courier New',
    'monospace',
  ];

  static bool useGoogleFonts = true;

  /// monospace text style for numbers, metrics, chips, timestamps, and badges
  static TextStyle mono({
    double fontSize = 13.5,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing = -0.2,
    double? height,
  }) {
    final effectiveColor = color ?? AppColors.textPrimary;
    if (useGoogleFonts) {
      try {
        return GoogleFonts.spaceMono(
          fontSize: fontSize,
          fontWeight: fontWeight,
          color: effectiveColor,
          letterSpacing: letterSpacing,
          height: height,
        );
      } catch (_) {}
    }
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallbacks,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: effectiveColor,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  /// standard sans style for body text and descriptions (all lowercase)
  static TextStyle sans({
    double fontSize = 14.5,
    FontWeight fontWeight = FontWeight.w400,
    Color? color,
    double? letterSpacing,
    double? height = 1.4,
  }) {
    final effectiveColor = color ?? AppColors.textPrimary;
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: effectiveColor,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  // pre-defined typography scales (evaluate dynamically based on active theme mode)
  static TextStyle get displayStat => mono(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        color: AppColors.textPrimary,
      );

  static TextStyle get headlineLarge => mono(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: AppColors.textPrimary,
      );

  static TextStyle get headlineMedium => mono(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: AppColors.textPrimary,
      );

  static TextStyle get headlineSmall => mono(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodyMedium => sans(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodySmall => sans(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: AppColors.textSecondary,
      );

  static TextStyle get labelMono => mono(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
      );

  static TextStyle get microBadge => mono(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: AppColors.textSecondary,
      );
}

/// extension to ensure strictly lowercase display string
extension LowercaseStringX on String {
  String toStrictLower() => toLowerCase();
}
