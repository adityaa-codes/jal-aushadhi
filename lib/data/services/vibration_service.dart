import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

class VibrationService {
  static final VibrationService instance = VibrationService._();
  VibrationService._();

  bool _hasVibrator = true;
  bool _initialized = false;
  bool isEnabled = true;

  void setEnabled(bool value) => isEnabled = value;

  Future<void> init() async {
    if (_initialized) return;
    try {
      _hasVibrator = await Vibration.hasVibrator();
    } catch (_) {
      _hasVibrator = false;
    }
    _initialized = true;
  }

  /// Snappy button tap haptic (crisp, subtle micro-click; no motor buzzing)
  Future<void> tap() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// Selection / toggle click (subtle tick for chips, segmented controls, steppers)
  Future<void> selection() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      try {
        await HapticFeedback.lightImpact();
      } catch (_) {}
    }
  }

  /// Success haptic (solid tactile snap for logging doses, water, and dialog completions)
  Future<void> success() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  /// Urgent reminder alert vibration (e.g. dose scheduled time or alarm test)
  Future<void> alert() async {
    if (!isEnabled) return;
    if (!_initialized) await init();
    try {
      if (_hasVibrator) {
        // Pattern: wait 0, vibrate 300, wait 150, vibrate 300, wait 150, vibrate 500
        await Vibration.vibrate(pattern: [0, 300, 150, 300, 150, 500]);
      } else {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {
      HapticFeedback.heavyImpact();
    }
  }
}
