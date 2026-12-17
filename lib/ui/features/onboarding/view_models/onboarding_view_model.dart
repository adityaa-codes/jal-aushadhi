import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../../../core/platform/runtime_platform.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';

class OnboardingViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepo;
  final MedicineRepository _medicineRepo;
  final NotificationService? _notificationService;
  final BiometricService? _biometricService;
  final bool? _enableNotificationsOverride;

  int _currentStep = 0;
  UserSettings _workingSettings;
  bool isCleanSlate;
  Medicine? _firstMedicine;
  bool _isLoading = false;
  bool _isNotificationGranted = false;
  bool _canScheduleExactAlarms = true;
  bool _isBiometricAvailable = false;
  bool _disposed = false;

  OnboardingViewModel({
    SettingsRepository? settingsRepo,
    MedicineRepository? medicineRepo,
    NotificationService? notificationService,
    BiometricService? biometricService,
    bool? enableNotificationScheduling,
    UserSettings? initialSettings,
    this.isCleanSlate = true,
    int initialStep = 0,
  })  : _settingsRepo = settingsRepo ?? SettingsRepository(),
        _medicineRepo = medicineRepo ?? MedicineRepository(),
        _notificationService = notificationService,
        _biometricService = biometricService,
        _enableNotificationsOverride = enableNotificationScheduling,
        _workingSettings = initialSettings ?? const UserSettings(),
        _currentStep = initialStep.clamp(0, 4);

  NotificationService get _notifications => _notificationService ?? NotificationService.instance;
  BiometricService get _biometrics => _biometricService ?? BiometricService.instance;

  // --- Getters ---
  int get currentStep => _currentStep;
  UserSettings get settings => _workingSettings;
  Medicine? get firstMedicine => _firstMedicine;
  bool get isLoading => _isLoading;
  bool get isNotificationGranted => _isNotificationGranted;
  bool get canScheduleExactAlarms => _canScheduleExactAlarms;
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

  void _logNonTestError(String action, Object error) {
    if (kDebugMode && !RuntimePlatform.isTestEnvironment) {
      debugPrint('OnboardingViewModel [$action]: $error');
    }
  }

  Future<void> checkSystemReadiness() async {
    try {
      final notifGranted = await _notifications.areNotificationsGranted();
      final exactAllowed = await _notifications.canScheduleExactAlarms();
      final bioAvailable = await _biometrics.isAvailable();
      _isNotificationGranted = notifGranted;
      _canScheduleExactAlarms = exactAllowed;
      _isBiometricAvailable = bioAvailable;
    } on MissingPluginException {
      // Expected in headless unit tests without OS platform channels.
    } catch (e) {
      _logNonTestError('checkSystemReadiness', e);
    } finally {
      _safeNotify();
    }
  }

  Future<void> requestNotificationPermission() async {
    try {
      final granted = await _notifications.requestNotificationPermissions();
      final exactAllowed = await _notifications.canScheduleExactAlarms();
      _isNotificationGranted = granted;
      _canScheduleExactAlarms = exactAllowed;
    } on MissingPluginException {
      _isNotificationGranted = false;
    } catch (e) {
      _logNonTestError('requestNotificationPermission', e);
      _isNotificationGranted = false;
    } finally {
      _safeNotify();
    }
  }

  /// Requests OS exact alarm permission and updates readiness state.
  Future<void> requestExactAlarmPermission() async {
    try {
      _canScheduleExactAlarms = await _notifications.requestExactAlarmPermission();
    } on MissingPluginException {
      _canScheduleExactAlarms = false;
    } catch (e) {
      _logNonTestError('requestExactAlarmPermission', e);
      _canScheduleExactAlarms = false;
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
  Future<void> completeOnboarding({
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
      final shouldSchedule = _enableNotificationsOverride ?? !RuntimePlatform.isTestEnvironment;
      if (shouldSchedule) {
        try {
          final medicines = await _medicineRepo.getMedicines();
          await _notifications.rescheduleAll(
            settings: finalSettings,
            medicines: medicines,
          );
        } catch (e) {
          _logNonTestError('completeOnboarding.rescheduleAll', e);
        }
      }

      onComplete?.call();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }
}
