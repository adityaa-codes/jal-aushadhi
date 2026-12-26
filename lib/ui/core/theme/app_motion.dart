import 'package:material_ui/material_ui.dart';

/// Shared calm motion durations and curves honoring the system reduced-motion setting.
class AppMotion {
  AppMotion._();

  static const Duration tap = Duration(milliseconds: 70);
  static const Duration tapRelease = Duration(milliseconds: 140);
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration medium = Duration(milliseconds: 240);
  static const Duration fill = Duration(milliseconds: 420);
  static const Duration waveSettle = Duration(milliseconds: 850);
  static const Duration entrance = Duration(milliseconds: 300);

  static const Curve curve = Curves.easeOutCubic;
  static const Curve popCurve = Curves.easeOutBack;

  /// Returns [Duration.zero] when reduced motion is enabled in [context].
  static Duration durationOf(BuildContext context, Duration duration) {
    return MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
  }

  static bool reduced(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}
