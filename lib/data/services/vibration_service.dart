import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../../core/platform/runtime_platform.dart';

class VibrationService {
  static VibrationService instance = VibrationService();
  VibrationService();

  bool _hasVibrator = true;
  bool _initialized = false;
  bool isEnabled = true;

  void setEnabled(bool value) => isEnabled = value;

  void _logNonTestError(String action, Object error) {
    if (kDebugMode && !RuntimePlatform.isTestEnvironment) {
      debugPrint('VibrationService [$action]: $error');
    }
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      _hasVibrator = await Vibration.hasVibrator();
    } on MissingPluginException {
      _hasVibrator = false;
    } catch (e) {
      _logNonTestError('init', e);
      _hasVibrator = false;
    }
    _initialized = true;
  }

  /// Snappy button tap haptic (crisp, subtle micro-click; no motor buzzing)
  Future<void> tap() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.lightImpact();
    } on MissingPluginException {
      // Expected on desktop/test environments without haptic platform channels.
    } catch (e) {
      _logNonTestError('tap', e);
    }
  }

  /// Selection / toggle click (subtle tick for chips, segmented controls, steppers)
  Future<void> selection() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {
      try {
        await HapticFeedback.lightImpact();
      } on MissingPluginException {
        // Expected on desktop/test environments without haptic platform channels.
      } catch (e) {
        _logNonTestError('selection', e);
      }
    }
  }

  /// Success haptic (solid tactile snap for logging doses, water, and dialog completions)
  Future<void> success() async {
    if (!isEnabled) return;
    try {
      await HapticFeedback.mediumImpact();
    } on MissingPluginException {
      // Expected on desktop/test environments without haptic platform channels.
    } catch (e) {
      _logNonTestError('success', e);
    }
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
        unawaited(HapticFeedback.heavyImpact());
      }
    } catch (e) {
      _logNonTestError('alert', e);
      unawaited(HapticFeedback.heavyImpact());
    }
  }
}
