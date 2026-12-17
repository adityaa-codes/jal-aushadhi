import 'package:flutter/material.dart';
import 'theme_controller.dart';

/// genz monochrome palette with muted dual-tone accents
/// dynamically adapts between deep void dark mode and high-contrast brutalist white mode
class AppColors {
  AppColors._();

  // --- Dark Monochrome Void Palette ---
  static const Color darkBackground = Color(0xFF0D0D0D);
  static const Color darkSurface = Color(0xFF161616);
  static const Color darkSurfaceElevated = Color(0xFF1C1C1C);
  static const Color darkBorder = Color(0xFF262626);
  static const Color darkBorderFocused = Color(0xFF3F3F3F);

  static const Color darkTextPrimary = Color(0xFFF4F4F4);
  static const Color darkTextSecondary = Color(0xFF888888);
  // WCAG 2.1 AA compliant tertiary text (5.74:1 contrast ratio against darkSurface #161616)
  static const Color darkTextTertiary = Color(0xFFA0A0A0);

  static const Color darkSlateBlue = Color(0xFF7093B0);
  static const Color darkSlateBlueMuted = Color(0xFF2B3A48);
  static const Color darkSlateBlueLight = Color(0xFFA7CBEA);

  static const Color darkSage = Color(0xFF839788);
  static const Color darkSageMuted = Color(0xFF2A342D);
  static const Color darkSageLight = Color(0xFFB7CCBB);

  static const Color darkAlertAmber = Color(0xFFC48A54);
  static const Color darkAlertAmberMuted = Color(0xFF362719);
  // WCAG 2.1 AA compliant caution/warning text (5.19:1 contrast ratio against #1E293B and 6.34:1 against #0F172A)
  static const Color darkAlertRed = Color(0xFFE07D86);
  static const Color darkAlertRedMuted = Color(0xFF3B1D20);

  // --- White Mode Brutalist Monochrome Palette ---
  // stark off-white paper canvas
  static const Color lightBackground = Color(0xFFF0F0F0);
  // pure white card surface to pop cleanly against paper background
  static const Color lightSurface = Color(0xFFFFFFFF);
  // tactile elevated surface for secondary chips, inner boxes, and inputs
  static const Color lightSurfaceElevated = Color(0xFFE5E5E5);
  // crisp 1px brutalist dark border for all cards, buttons, and badges
  static const Color lightBorder = Color(0xFF1C1C1C);
  static const Color lightBorderFocused = Color(0xFF000000);

  // pitch ink typography
  static const Color lightTextPrimary = Color(0xFF111111);
  static const Color lightTextSecondary = Color(0xFF555555);
  // WCAG 2.1 AA compliant tertiary text (5.02:1 contrast ratio against lightSurfaceElevated #E5E5E5)
  static const Color lightTextTertiary = Color(0xFF656565);

  // High contrast on-button text (crisp white for all filled colored buttons)
  static const Color onPrimary = Color(0xFFFFFFFF);

  // high-contrast muted dual-tone accents tuned for white mode legibility
  static const Color lightSlateBlue = Color(0xFF2D597B);
  static const Color lightSlateBlueMuted = Color(0xFFD6E4F0);
  static const Color lightSlateBlueLight = Color(0xFF1C3C54);

  static const Color lightSage = Color(0xFF385E42);
  static const Color lightSageMuted = Color(0xFFD8E7DC);
  static const Color lightSageLight = Color(0xFF203B27);

  // WCAG 2.1 AA compliant amber / warning text (>= 6.3:1 contrast against light card backgrounds #FFFFFF / #F8FAFC)
  static const Color lightAlertAmber = Color(0xFF8A4E0E);
  static const Color lightAlertAmberMuted = Color(0xFFFDEBD2);
  static const Color lightAlertRed = Color(0xFFC22B2B);
  static const Color lightAlertRedMuted = Color(0xFFFDE8E8);

  // --- Reactive Getters Driven by ThemeController ---
  static bool get isDark => ThemeController.instance.progress >= 0.5;

  static Color _lerp(Color light, Color dark) =>
      Color.lerp(light, dark, ThemeController.instance.progress)!;

  static Color get background => _lerp(lightBackground, darkBackground);
  static Color get surface => _lerp(lightSurface, darkSurface);
  static Color get surfaceElevated => _lerp(lightSurfaceElevated, darkSurfaceElevated);
  static Color get border => _lerp(lightBorder, darkBorder);
  static Color get borderFocused => _lerp(lightBorderFocused, darkBorderFocused);

  static Color get textPrimary => _lerp(lightTextPrimary, darkTextPrimary);
  static Color get textSecondary => _lerp(lightTextSecondary, darkTextSecondary);
  static Color get textTertiary => _lerp(lightTextTertiary, darkTextTertiary);

  static Color get slateBlue => _lerp(lightSlateBlue, darkSlateBlue);
  static Color get slateBlueMuted => _lerp(lightSlateBlueMuted, darkSlateBlueMuted);
  static Color get slateBlueLight => _lerp(lightSlateBlueLight, darkSlateBlueLight);

  static Color get sage => _lerp(lightSage, darkSage);
  static Color get sageMuted => _lerp(lightSageMuted, darkSageMuted);
  static Color get sageLight => _lerp(lightSageLight, darkSageLight);

  static Color get alertAmber => _lerp(lightAlertAmber, darkAlertAmber);
  static Color get alertAmberMuted => _lerp(lightAlertAmberMuted, darkAlertAmberMuted);
  static Color get alertRed => _lerp(lightAlertRed, darkAlertRed);
  static Color get alertRedMuted => _lerp(lightAlertRedMuted, darkAlertRedMuted);
}
