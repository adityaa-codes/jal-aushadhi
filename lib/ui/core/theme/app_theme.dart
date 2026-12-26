import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      extensions: const [AppColorTokens.dark],
      scaffoldBackgroundColor: AppColors.darkBackground,
      canvasColor: AppColors.darkBackground,
      cardColor: AppColors.darkSurface,
      primaryColor: AppColors.darkSlateBlue,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.darkSlateBlue,
        onPrimary: AppColors.darkBackground,
        primaryContainer: AppColors.darkSlateBlueMuted,
        onPrimaryContainer: AppColors.darkSlateBlueLight,
        secondary: AppColors.darkSage,
        onSecondary: AppColors.darkBackground,
        secondaryContainer: AppColors.darkSageMuted,
        onSecondaryContainer: AppColors.darkSageLight,
        tertiary: AppColors.darkAlertAmber,
        onTertiary: AppColors.darkBackground,
        tertiaryContainer: AppColors.darkAlertAmberMuted,
        onTertiaryContainer: AppColors.darkAlertAmber,
        error: AppColors.darkAlertRed,
        onError: AppColors.darkBackground,
        errorContainer: AppColors.darkAlertRedMuted,
        onErrorContainer: AppColors.darkAlertRed,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkTextPrimary,
        onSurfaceVariant: AppColors.darkTextSecondary,
        surfaceContainerLowest: AppColors.darkBackground,
        surfaceContainerLow: AppColors.darkSurface,
        surfaceContainer: AppColors.darkSurface,
        surfaceContainerHigh: AppColors.darkSurfaceElevated,
        surfaceContainerHighest: AppColors.darkSurfaceElevated,
        outline: AppColors.darkBorder,
        outlineVariant: AppColors.darkBorder,
      ),
      textTheme: TextTheme(
        displayLarge: AppTypography.displayStat.copyWith(color: AppColors.darkTextPrimary),
        headlineLarge: AppTypography.headlineLarge.copyWith(color: AppColors.darkTextPrimary),
        headlineMedium: AppTypography.headlineMedium.copyWith(color: AppColors.darkTextPrimary),
        headlineSmall: AppTypography.headlineSmall.copyWith(color: AppColors.darkTextPrimary),
        bodyMedium: AppTypography.bodyMedium.copyWith(color: AppColors.darkTextPrimary),
        bodySmall: AppTypography.bodySmall.copyWith(color: AppColors.darkTextSecondary),
        labelLarge: AppTypography.labelMono.copyWith(color: AppColors.darkTextPrimary),
        labelMedium: AppTypography.labelMono.copyWith(color: AppColors.darkTextSecondary),
        labelSmall: AppTypography.microBadge.copyWith(color: AppColors.darkTextSecondary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.darkTextPrimary.withValues(alpha: 0.08),
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headlineSmall.copyWith(color: AppColors.darkTextPrimary),
        iconTheme: const IconThemeData(color: AppColors.darkTextPrimary, size: 20),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurfaceElevated,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        hintStyle: AppTypography.sans(fontSize: 13.5, color: AppColors.darkTextTertiary),
        labelStyle: AppTypography.sans(fontSize: 13, color: AppColors.darkTextSecondary),
        floatingLabelStyle: AppTypography.sans(fontSize: 12.5, color: AppColors.darkSlateBlue),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.darkTextPrimary.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.darkTextPrimary.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkSlateBlue, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkAlertRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.darkAlertRed, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.darkBorderFocused.withValues(alpha: 0.25),
          focusBorderColor: AppColors.darkBorderFocused,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.darkBorderFocused.withValues(alpha: 0.25),
          focusBorderColor: AppColors.darkBorderFocused,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.darkBorderFocused.withValues(alpha: 0.25),
          focusBorderColor: AppColors.darkBorderFocused,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.darkBorderFocused.withValues(alpha: 0.25),
          focusBorderColor: AppColors.darkBorderFocused,
        ),
      ),
      switchTheme: _switchFocusTheme(
        focusOverlay: AppColors.darkBorderFocused.withValues(alpha: 0.25),
        restOutline: AppColors.darkBorder,
        focusOutline: AppColors.darkBorderFocused,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkSurface,
        modalBackgroundColor: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ClinicalPageTransitionsBuilder(),
          TargetPlatform.iOS: ClinicalPageTransitionsBuilder(),
          TargetPlatform.linux: ClinicalPageTransitionsBuilder(),
          TargetPlatform.macOS: ClinicalPageTransitionsBuilder(),
          TargetPlatform.windows: ClinicalPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      extensions: const [AppColorTokens.light],
      scaffoldBackgroundColor: AppColors.lightBackground,
      canvasColor: AppColors.lightBackground,
      cardColor: AppColors.lightSurface,
      primaryColor: AppColors.lightSlateBlue,
      colorScheme: const ColorScheme.light(
        primary: AppColors.lightSlateBlue,
        onPrimary: Colors.white,
        primaryContainer: AppColors.lightSlateBlueMuted,
        onPrimaryContainer: AppColors.lightSlateBlueLight,
        secondary: AppColors.lightSage,
        onSecondary: Colors.white,
        secondaryContainer: AppColors.lightSageMuted,
        onSecondaryContainer: AppColors.lightSageLight,
        tertiary: AppColors.lightAlertAmber,
        onTertiary: Colors.white,
        tertiaryContainer: AppColors.lightAlertAmberMuted,
        onTertiaryContainer: AppColors.lightAlertAmber,
        error: AppColors.lightAlertRed,
        onError: Colors.white,
        errorContainer: AppColors.lightAlertRedMuted,
        onErrorContainer: AppColors.lightAlertRed,
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightTextPrimary,
        onSurfaceVariant: AppColors.lightTextSecondary,
        surfaceContainerLowest: AppColors.lightBackground,
        surfaceContainerLow: AppColors.lightSurface,
        surfaceContainer: AppColors.lightSurface,
        surfaceContainerHigh: AppColors.lightSurfaceElevated,
        surfaceContainerHighest: AppColors.lightSurfaceElevated,
        outline: AppColors.lightBorder,
        outlineVariant: AppColors.lightBorder,
      ),
      textTheme: TextTheme(
        displayLarge: AppTypography.displayStat.copyWith(color: AppColors.lightTextPrimary),
        headlineLarge: AppTypography.headlineLarge.copyWith(color: AppColors.lightTextPrimary),
        headlineMedium: AppTypography.headlineMedium.copyWith(color: AppColors.lightTextPrimary),
        headlineSmall: AppTypography.headlineSmall.copyWith(color: AppColors.lightTextPrimary),
        bodyMedium: AppTypography.bodyMedium.copyWith(color: AppColors.lightTextPrimary),
        bodySmall: AppTypography.bodySmall.copyWith(color: AppColors.lightTextSecondary),
        labelLarge: AppTypography.labelMono.copyWith(color: AppColors.lightTextPrimary),
        labelMedium: AppTypography.labelMono.copyWith(color: AppColors.lightTextSecondary),
        labelSmall: AppTypography.microBadge.copyWith(color: AppColors.lightTextSecondary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.lightTextPrimary.withValues(alpha: 0.08),
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headlineSmall.copyWith(color: AppColors.lightTextPrimary),
        iconTheme: const IconThemeData(color: AppColors.lightTextPrimary, size: 20),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurfaceElevated,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 48),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        hintStyle: AppTypography.sans(fontSize: 13.5, color: AppColors.lightTextTertiary),
        labelStyle: AppTypography.sans(fontSize: 13, color: AppColors.lightTextSecondary),
        floatingLabelStyle: AppTypography.sans(fontSize: 12.5, color: AppColors.lightSlateBlue),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.lightTextPrimary.withValues(alpha: 0.08)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.lightTextPrimary.withValues(alpha: 0.08)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightSlateBlue, width: 2.0),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightAlertRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightAlertRed, width: 2.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.lightBorderFocused.withValues(alpha: 0.16),
          focusBorderColor: AppColors.lightBorderFocused,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.lightBorderFocused.withValues(alpha: 0.16),
          focusBorderColor: AppColors.lightBorderFocused,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.lightBorderFocused.withValues(alpha: 0.16),
          focusBorderColor: AppColors.lightBorderFocused,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: _buttonFocusStyle(
          focusOverlay: AppColors.lightBorderFocused.withValues(alpha: 0.16),
          focusBorderColor: AppColors.lightBorderFocused,
        ),
      ),
      switchTheme: _switchFocusTheme(
        focusOverlay: AppColors.lightBorderFocused.withValues(alpha: 0.16),
        restOutline: AppColors.lightBorder,
        focusOutline: AppColors.lightBorderFocused,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.lightSurface,
        modalBackgroundColor: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ClinicalPageTransitionsBuilder(),
          TargetPlatform.iOS: ClinicalPageTransitionsBuilder(),
          TargetPlatform.linux: ClinicalPageTransitionsBuilder(),
          TargetPlatform.macOS: ClinicalPageTransitionsBuilder(),
          TargetPlatform.windows: ClinicalPageTransitionsBuilder(),
        },
      ),
    );
  }

  static ButtonStyle _buttonFocusStyle({
    required Color focusOverlay,
    required Color focusBorderColor,
  }) {
    return ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size(48, 40)),
      padding: const WidgetStatePropertyAll<EdgeInsetsGeometry>(
        EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      visualDensity: VisualDensity.standard,
      tapTargetSize: MaterialTapTargetSize.padded,
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.hovered)) {
          return focusOverlay;
        }
        return null;
      }),
      side: WidgetStateProperty.resolveWith<BorderSide?>((states) {
        if (states.contains(WidgetState.focused)) {
          return BorderSide(color: focusBorderColor, width: 2.0);
        }
        return null;
      }),
    );
  }

  static SwitchThemeData _switchFocusTheme({
    required Color focusOverlay,
    required Color restOutline,
    required Color focusOutline,
  }) {
    return SwitchThemeData(
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.hovered)) {
          return focusOverlay;
        }
        return null;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
        (states) =>
            states.contains(WidgetState.focused) ? focusOutline : restOutline,
      ),
      trackOutlineWidth: WidgetStateProperty.resolveWith<double>(
        (states) => states.contains(WidgetState.focused) ? 2.0 : 1.0,
      ),
    );
  }
}

/// Tactile, brutalist clinical page transitions builder featuring a subtle elevation
/// vertical slide combined with an organic fade-in/fade-out for pushed routes.
class ClinicalPageTransitionsBuilder extends PageTransitionsBuilder {
  const ClinicalPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final curvedAnimation = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final secondaryCurved = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.0, 0.035),
        end: Offset.zero,
      ).animate(curvedAnimation),
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curvedAnimation),
        child: FadeTransition(
          opacity: Tween<double>(begin: 1.0, end: 0.90).animate(secondaryCurved),
          child: child,
        ),
      ),
    );
  }
}

