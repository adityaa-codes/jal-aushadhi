import 'package:flutter/material.dart';
import 'theme_controller.dart';

/// Monochrome dual-tone palette tuned for WCAG 2.1 AA legibility in dark and white modes.
class AppColors {
  AppColors._();

  // --- Dark Monochrome Void Palette ---
  static const Color darkBackground = Color(0xFF0D0D0D);
  static const Color darkSurface = Color(0xFF161616);
  static const Color darkSurfaceElevated = Color(0xFF1C1C1C);
  // WCAG 1.4.11 >= 3.0:1 UI border contrast against darkSurfaceElevated (#1C1C1C).
  static const Color darkBorder = Color(0xFF6A6A6A);
  static const Color darkBorderFocused = Color(0xFF9A9A9A);

  static const Color darkTextPrimary = Color(0xFFF4F4F4);
  // WCAG 2.1 AA >= 4.5:1 across darkSurfaceElevated and muted surfaces.
  static const Color darkTextSecondary = Color(0xFFADADAD);
  static const Color darkTextTertiary = Color(0xFF969696);

  static const Color darkSlateBlue = Color(0xFF7FA4C2);
  static const Color darkSlateBlueMuted = Color(0xFF1E2933);
  static const Color darkSlateBlueLight = Color(0xFFA7CBEA);

  static const Color darkSage = Color(0xFF91A896);
  static const Color darkSageMuted = Color(0xFF1E2620);
  static const Color darkSageLight = Color(0xFFB7CCBB);

  static const Color darkAlertAmber = Color(0xFFC48A54);
  static const Color darkAlertAmberMuted = Color(0xFF281D12);
  static const Color darkAlertRed = Color(0xFFE07D86);
  static const Color darkAlertRedMuted = Color(0xFF3B1D20);

  // --- White Mode Brutalist Monochrome Palette ---
  static const Color lightBackground = Color(0xFFF0F0F0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFE5E5E5);
  static const Color lightBorder = Color(0xFF1C1C1C);
  static const Color lightBorderFocused = Color(0xFF000000);

  static const Color lightTextPrimary = Color(0xFF111111);
  static const Color lightTextSecondary = Color(0xFF525252);
  // WCAG 2.1 AA >= 4.5:1 against lightSurfaceElevated (#E5E5E5) and muted cards.
  static const Color lightTextTertiary = Color(0xFF5C5C5C);

  static const Color lightOnPrimary = Color(0xFFFFFFFF);

  static const Color lightSlateBlue = Color(0xFF2D597B);
  static const Color lightSlateBlueMuted = Color(0xFFD6E4F0);
  static const Color lightSlateBlueLight = Color(0xFF1C3C54);

  static const Color lightSage = Color(0xFF385E42);
  static const Color lightSageMuted = Color(0xFFD8E7DC);
  static const Color lightSageLight = Color(0xFF203B27);

  static const Color lightAlertAmber = Color(0xFF8A4E0E);
  static const Color lightAlertAmberMuted = Color(0xFFFDEBD2);
  static const Color lightAlertRed = Color(0xFFC22B2B);
  static const Color lightAlertRedMuted = Color(0xFFFDE8E8);

  // --- Context-Aware ThemeExtension & Static Fallback Accessors ---
  static AppColorTokens of(BuildContext context) {
    return Theme.of(context).extension<AppColorTokens>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColorTokens.dark
            : AppColorTokens.light);
  }

  static bool get isDark => ThemeController.instance.isDarkMode;
  static AppColorTokens get _tokens =>
      isDark ? AppColorTokens.dark : AppColorTokens.light;

  static Color get background => _tokens.background;
  static Color get surface => _tokens.surface;
  static Color get surfaceElevated => _tokens.surfaceElevated;
  static Color get border => _tokens.border;
  static Color get borderFocused => _tokens.borderFocused;

  static Color get textPrimary => _tokens.textPrimary;
  static Color get textSecondary => _tokens.textSecondary;
  static Color get textTertiary => _tokens.textTertiary;
  static Color get onPrimary => _tokens.onPrimary;

  static Color get slateBlue => _tokens.slateBlue;
  static Color get slateBlueMuted => _tokens.slateBlueMuted;
  static Color get slateBlueLight => _tokens.slateBlueLight;

  static Color get sage => _tokens.sage;
  static Color get sageMuted => _tokens.sageMuted;
  static Color get sageLight => _tokens.sageLight;

  static Color get alertAmber => _tokens.alertAmber;
  static Color get alertAmberMuted => _tokens.alertAmberMuted;
  static Color get alertRed => _tokens.alertRed;
  static Color get alertRedMuted => _tokens.alertRedMuted;
}

@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color borderFocused;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color onPrimary;
  final Color slateBlue;
  final Color slateBlueMuted;
  final Color slateBlueLight;
  final Color sage;
  final Color sageMuted;
  final Color sageLight;
  final Color alertAmber;
  final Color alertAmberMuted;
  final Color alertRed;
  final Color alertRedMuted;

  const AppColorTokens({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.borderFocused,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.onPrimary,
    required this.slateBlue,
    required this.slateBlueMuted,
    required this.slateBlueLight,
    required this.sage,
    required this.sageMuted,
    required this.sageLight,
    required this.alertAmber,
    required this.alertAmberMuted,
    required this.alertRed,
    required this.alertRedMuted,
  });

  static const AppColorTokens dark = AppColorTokens(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceElevated: AppColors.darkSurfaceElevated,
    border: AppColors.darkBorder,
    borderFocused: AppColors.darkBorderFocused,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textTertiary: AppColors.darkTextTertiary,
    onPrimary: AppColors.darkBackground,
    slateBlue: AppColors.darkSlateBlue,
    slateBlueMuted: AppColors.darkSlateBlueMuted,
    slateBlueLight: AppColors.darkSlateBlueLight,
    sage: AppColors.darkSage,
    sageMuted: AppColors.darkSageMuted,
    sageLight: AppColors.darkSageLight,
    alertAmber: AppColors.darkAlertAmber,
    alertAmberMuted: AppColors.darkAlertAmberMuted,
    alertRed: AppColors.darkAlertRed,
    alertRedMuted: AppColors.darkAlertRedMuted,
  );

  static const AppColorTokens light = AppColorTokens(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceElevated: AppColors.lightSurfaceElevated,
    border: AppColors.lightBorder,
    borderFocused: AppColors.lightBorderFocused,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textTertiary: AppColors.lightTextTertiary,
    onPrimary: AppColors.lightOnPrimary,
    slateBlue: AppColors.lightSlateBlue,
    slateBlueMuted: AppColors.lightSlateBlueMuted,
    slateBlueLight: AppColors.lightSlateBlueLight,
    sage: AppColors.lightSage,
    sageMuted: AppColors.lightSageMuted,
    sageLight: AppColors.lightSageLight,
    alertAmber: AppColors.lightAlertAmber,
    alertAmberMuted: AppColors.lightAlertAmberMuted,
    alertRed: AppColors.lightAlertRed,
    alertRedMuted: AppColors.lightAlertRedMuted,
  );

  @override
  AppColorTokens copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? borderFocused,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? onPrimary,
    Color? slateBlue,
    Color? slateBlueMuted,
    Color? slateBlueLight,
    Color? sage,
    Color? sageMuted,
    Color? sageLight,
    Color? alertAmber,
    Color? alertAmberMuted,
    Color? alertRed,
    Color? alertRedMuted,
  }) {
    return AppColorTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      borderFocused: borderFocused ?? this.borderFocused,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      onPrimary: onPrimary ?? this.onPrimary,
      slateBlue: slateBlue ?? this.slateBlue,
      slateBlueMuted: slateBlueMuted ?? this.slateBlueMuted,
      slateBlueLight: slateBlueLight ?? this.slateBlueLight,
      sage: sage ?? this.sage,
      sageMuted: sageMuted ?? this.sageMuted,
      sageLight: sageLight ?? this.sageLight,
      alertAmber: alertAmber ?? this.alertAmber,
      alertAmberMuted: alertAmberMuted ?? this.alertAmberMuted,
      alertRed: alertRed ?? this.alertRed,
      alertRedMuted: alertRedMuted ?? this.alertRedMuted,
    );
  }

  @override
  AppColorTokens lerp(ThemeExtension<AppColorTokens>? other, double t) {
    if (other is! AppColorTokens) return this;
    return AppColorTokens(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderFocused: Color.lerp(borderFocused, other.borderFocused, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      slateBlue: Color.lerp(slateBlue, other.slateBlue, t)!,
      slateBlueMuted: Color.lerp(slateBlueMuted, other.slateBlueMuted, t)!,
      slateBlueLight: Color.lerp(slateBlueLight, other.slateBlueLight, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      sageMuted: Color.lerp(sageMuted, other.sageMuted, t)!,
      sageLight: Color.lerp(sageLight, other.sageLight, t)!,
      alertAmber: Color.lerp(alertAmber, other.alertAmber, t)!,
      alertAmberMuted: Color.lerp(alertAmberMuted, other.alertAmberMuted, t)!,
      alertRed: Color.lerp(alertRed, other.alertRed, t)!,
      alertRedMuted: Color.lerp(alertRedMuted, other.alertRedMuted, t)!,
    );
  }
}
