import 'package:material_ui/material_ui.dart';

/// Calm stepped tonal slate and warm light palette tuned for WCAG 2.1 AA contrast.
class AppColors {
  AppColors._();

  // --- Calm Dark Slate Palette ---
  static const Color darkBackground = Color(0xFF111418);
  static const Color darkSurface = Color(0xFF181C21);
  static const Color darkSurfaceElevated = Color(0xFF20252C);
  // Subtle slate hairline kept >= 3.0:1 on darkSurfaceElevated for UI controls.
  static const Color darkBorder = Color(0xFF667282);
  static const Color darkBorderFocused = Color(0xFF9BB0C9);

  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  // WCAG 2.1 AA >= 4.5:1 across darkSurfaceElevated and muted surfaces.
  static const Color darkTextSecondary = Color(0xFFAAB5C3);
  static const Color darkTextTertiary = Color(0xFF94A1B2);

  static const Color darkSlateBlue = Color(0xFF7CB7E8);
  static const Color darkSlateBlueMuted = Color(0xFF1A2835);
  static const Color darkSlateBlueLight = Color(0xFFB6D8F4);

  static const Color darkSage = Color(0xFF86B89A);
  static const Color darkSageMuted = Color(0xFF1A2922);
  static const Color darkSageLight = Color(0xFFB6DBC4);

  static const Color darkAlertAmber = Color(0xFFE0A458);
  static const Color darkAlertAmberMuted = Color(0xFF2B2114);
  static const Color darkAlertRed = Color(0xFFE5868E);
  static const Color darkAlertRedMuted = Color(0xFF351D21);

  // --- Calm Warm Light Palette ---
  static const Color lightBackground = Color(0xFFF4F6F8);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFEAEFF4);
  static const Color lightBorder = Color(0xFF6B7785);
  static const Color lightBorderFocused = Color(0xFF1F2937);

  static const Color lightTextPrimary = Color(0xFF14181F);
  static const Color lightTextSecondary = Color(0xFF475261);
  static const Color lightTextTertiary = Color(0xFF546070);

  static const Color lightOnPrimary = Color(0xFFFFFFFF);

  static const Color lightSlateBlue = Color(0xFF215D87);
  static const Color lightSlateBlueMuted = Color(0xFFDFEDF7);
  static const Color lightSlateBlueLight = Color(0xFF184566);

  static const Color lightSage = Color(0xFF2B6342);
  static const Color lightSageMuted = Color(0xFFDFEEE4);
  static const Color lightSageLight = Color(0xFF1D462E);

  static const Color lightAlertAmber = Color(0xFF874D0B);
  static const Color lightAlertAmberMuted = Color(0xFFFCECD6);
  static const Color lightAlertRed = Color(0xFFA82730);
  static const Color lightAlertRedMuted = Color(0xFFFBE6E8);

  /// Resolves the theme-aware [AppColorTokens] extension from [context].
  static AppColorTokens of(BuildContext context) {
    return Theme.of(context).extension<AppColorTokens>() ??
        (Theme.of(context).brightness == Brightness.dark
            ? AppColorTokens.dark
            : AppColorTokens.light);
  }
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
