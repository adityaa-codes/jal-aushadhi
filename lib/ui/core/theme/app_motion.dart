import 'package:material_ui/material_ui.dart';

/// Shared calm motion durations and curves honoring the system reduced-motion setting.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration tabTransition = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 220);
  static const Duration guardFade = Duration(milliseconds: 240);
  static const Duration entrance = Duration(milliseconds: 260);
  static const Duration barFill = Duration(milliseconds: 280);
  static const Duration fill = Duration(milliseconds: 360);

  static const double largeTextBreakpoint = 1.35;

  static const Curve curve = Curves.easeOutCubic;
  static const Curve reverseCurve = Curves.easeInCubic;

  /// Returns `true` when the active text scale exceeds [largeTextBreakpoint].
  static bool isLargeText(BuildContext context) {
    return MediaQuery.textScalerOf(context).scale(1.0) > largeTextBreakpoint;
  }

  /// Returns [Duration.zero] when reduced motion is enabled in [context].
  static Duration durationOf(BuildContext context, Duration duration) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  }

  static bool reduced(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}
