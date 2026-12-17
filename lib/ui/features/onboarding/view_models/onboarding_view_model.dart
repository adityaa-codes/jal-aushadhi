import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';
import '../../shell/views/main_shell_screen.dart';

class OnboardingViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepo;
  final MedicineRepository _medicineRepo;

  int _currentStep = 0;
  UserSettings _workingSettings;
  bool isCleanSlate;
  Medicine? _firstMedicine;
  bool _isLoading = false;
  bool _isNotificationGranted = false;
  bool _isBiometricAvailable = false;
  bool _disposed = false;

  OnboardingViewModel({
    SettingsRepository? settingsRepo,
    MedicineRepository? medicineRepo,
    UserSettings? initialSettings,
    this.isCleanSlate = true,
    int initialStep = 0,
  })  : _settingsRepo = settingsRepo ?? SettingsRepository(),
        _medicineRepo = medicineRepo ?? MedicineRepository(),
        _workingSettings = initialSettings ?? const UserSettings(),
        _currentStep = initialStep.clamp(0, 4);

  // --- Getters ---
  int get currentStep => _currentStep;
  UserSettings get settings => _workingSettings;
  Medicine? get firstMedicine => _firstMedicine;
  bool get isLoading => _isLoading;
  bool get isNotificationGranted => _isNotificationGranted;
  bool get isBiometricAvailable => _isBiometricAvailable;
  bool get isFirstStep => _currentStep == 0;
  bool get isLastStep => _currentStep == 4;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  // --- Wizard Step Navigation ---
  void nextStep() {
    if (_currentStep < 4) {
      _currentStep++;
      _safeNotify();
    }
  }

  void prevStep() {
    if (_currentStep > 0) {
      _currentStep--;
      _safeNotify();
    }
  }

  void goToStep(int step) {
    final target = step.clamp(0, 4);
    if (_currentStep != target) {
      _currentStep = target;
      _safeNotify();
    }
  }

  // --- Step 1: Biometric Hydration Baseline Updates ---
  void updateWeight(double weight) {
    _workingSettings = _workingSettings.copyWith(bodyWeightKg: weight);
    _safeNotify();
  }

  void updateActivity(String activity) {
    _workingSettings = _workingSettings.copyWith(activityLevel: activity.toLowerCase());
    _safeNotify();
  }

  void updateCalorie(int calorie) {
    _workingSettings = _workingSettings.copyWith(calorieTarget: calorie);
    _safeNotify();
  }

  void updateCustomTarget(int? customTarget) {
    if (customTarget == null) {
      _workingSettings = _workingSettings.copyWith(clearCustomTarget: true);
    } else {
      _workingSettings = _workingSettings.copyWith(customTargetWaterMl: customTarget);
    }
    _safeNotify();
  }

  // --- Step 2: Daily Routine & Meal Rhythm Updates ---
  void updateMealPause({int? pre, int? post}) {
    _workingSettings = _workingSettings.copyWith(
      pauseBeforeMealMinutes: pre ?? _workingSettings.pauseBeforeMealMinutes,
      pauseAfterMealMinutes: post ?? _workingSettings.pauseAfterMealMinutes,
    );
    _safeNotify();
  }

  void updateRoutineTimes({
    String? wake,
    String? sleep,
    String? breakfast,
    String? lunch,
    String? dinner,
  }) {
    _workingSettings = _workingSettings.copyWith(
      wakeTime: wake ?? _workingSettings.wakeTime,
      sleepTime: sleep ?? _workingSettings.sleepTime,
      breakfastTime: breakfast ?? _workingSettings.breakfastTime,
      lunchTime: lunch ?? _workingSettings.lunchTime,
      dinnerTime: dinner ?? _workingSettings.dinnerTime,
    );
    _safeNotify();
  }

  // --- Step 3: System Readiness & Permissions Updates ---
  void updateBiometricLock(bool enabled) {
    _workingSettings = _workingSettings.copyWith(biometricLockEnabled: enabled);
    _safeNotify();
  }

  void setCleanSlate(bool clean) {
    isCleanSlate = clean;
    _safeNotify();
  }

  Future<void> checkSystemReadiness() async {
    try {
      final notifGranted = await NotificationService.instance.areNotificationsGranted();
      final bioAvailable = await BiometricService.instance.isAvailable();
      _isNotificationGranted = notifGranted;
      _isBiometricAvailable = bioAvailable;
    } catch (_) {
      // Graceful degradation in mock or headless tests
    } finally {
      _safeNotify();
    }
  }

  Future<void> requestNotificationPermission() async {
    try {
      final granted = await NotificationService.instance.requestNotificationPermissions();
      _isNotificationGranted = granted;
    } catch (_) {
      _isNotificationGranted = false;
    } finally {
      _safeNotify();
    }
  }

  // --- Step 4: Medicine Staging ---
  void setFirstMedicine(Medicine? medicine) {
    _firstMedicine = medicine;
    _safeNotify();
  }

  // --- Onboarding Finalization ---
  Future<void> completeOnboarding(
    BuildContext? context, {
    VoidCallback? onComplete,
    bool isReplay = false,
  }) async {
    _isLoading = true;
    _safeNotify();

    try {
      final finalSettings = _workingSettings.copyWith(hasCompletedOnboarding: true);

      if (isReplay) {
        await _settingsRepo.saveSettings(finalSettings);
        if (_firstMedicine != null) {
          await _medicineRepo.addMedicine(_firstMedicine!);
        }
      } else {
        await _settingsRepo.completeOnboarding(
          finalSettings,
          isCleanSlate: isCleanSlate,
          firstMedicine: _firstMedicine,
        );
      }

      // Schedule all notification cadences safely (skip in test environment to avoid timer leakage)
      if (!Platform.environment.containsKey('FLUTTER_TEST')) {
        try {
          final medicines = await _medicineRepo.getMedicines();
          await NotificationService.instance
              .rescheduleAll(
                settings: finalSettings,
                medicines: medicines,
              )
              .timeout(const Duration(milliseconds: 300), onTimeout: () {});
        } catch (_) {}
      }

      onComplete?.call();

      if (context != null && context.mounted) {
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainShellScreen()),
          );
        }
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }
}
