import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../core/platform/runtime_platform.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/hydration_schedule_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';

/// Manages the 4-step guided onboarding flow: routine & water goal, staged medicines,
/// personal cup sizes, optional first glass, permissions, and safe replay persistence.
class OnboardingViewModel extends ChangeNotifier {
  static const Uuid _uuid = Uuid();
  static const int totalSteps = 4;
  static const int lastStep = totalSteps - 1;

  static const List<int> preMealPauseOptions = [0, 15, 30, 45, 60];
  static const List<int> postMealPauseOptions = [15, 30, 45, 60, 90];
  static const List<String> customUnitOptions = ['mg', 'mcg', 'ml', 'iu', 'tabs'];
  static const List<String> customFormatOptions = ['pill', 'capsule', 'drops', 'syrup'];
  static const List<String> customFoodTimingOptions = [
    'before food',
    'with meal',
    'after food',
    'anytime',
  ];

  final SettingsRepository _settingsRepo;
  final MedicineRepository _medicineRepo;
  final WaterRepository _waterRepo;
  final NotificationService _notifications;
  final BiometricService _biometrics;
  final HydrationScheduleService _schedule;
  final VibrationService _vibration;
  final bool? _enableNotificationsOverride;

  int _currentStep = 0;
  UserSettings _workingSettings;
  bool isCleanSlate;
  Medicine? _firstMedicine;
  final List<Medicine> _stagedMedicines = [];
  bool _logFirstGlass = false;
  bool _isLoading = false;
  bool _isNotificationGranted = false;
  bool _canScheduleExactAlarms = true;
  bool _isBiometricAvailable = false;
  bool _isUpdatingBiometricLock = false;
  String? _biometricLockError;
  bool _disposed = false;

  // Custom first-medicine form state managed cleanly inside ViewModel.
  bool _isCustomMedicineExpanded = false;
  String? _customMedicineId;
  String _customMedicineName = 'Atorvastatin';
  String _customDosage = '20';
  String _customUnit = 'mg';
  String _customFormat = 'pill';
  String _customScheduledTime = '21:00';
  String _customFoodTiming = 'after food';
  int _customStock = 30;
  int _customRefillThreshold = 7;
  bool _customIsCritical = false;
  String? _customNameError;
  String? _customDosageError;

  OnboardingViewModel._({
    required SettingsRepository settingsRepo,
    required MedicineRepository medicineRepo,
    required WaterRepository waterRepo,
    required NotificationService notificationService,
    required BiometricService biometricService,
    required HydrationScheduleService scheduleService,
    required VibrationService vibrationService,
    bool? enableNotificationScheduling,
    required UserSettings initialSettings,
    required this.isCleanSlate,
    required int initialStep,
  })  : _settingsRepo = settingsRepo,
        _medicineRepo = medicineRepo,
        _waterRepo = waterRepo,
        _notifications = notificationService,
        _biometrics = biometricService,
        _schedule = scheduleService,
        _vibration = vibrationService,
        _enableNotificationsOverride = enableNotificationScheduling,
        _workingSettings = initialSettings,
        _currentStep = initialStep.clamp(0, lastStep);

  factory OnboardingViewModel({
    AppDependencies? dependencies,
    SettingsRepository? settingsRepo,
    MedicineRepository? medicineRepo,
    WaterRepository? waterRepo,
    NotificationService? notificationService,
    BiometricService? biometricService,
    HydrationScheduleService? scheduleService,
    VibrationService? vibrationService,
    bool? enableNotificationScheduling,
    UserSettings? initialSettings,
    bool isCleanSlate = true,
    int initialStep = 0,
  }) {
    final resolvedDeps = dependencies ?? AppDependencies.legacyBridge();
    return OnboardingViewModel._(
      settingsRepo: settingsRepo ?? resolvedDeps.settingsRepo,
      medicineRepo: medicineRepo ?? resolvedDeps.medicineRepo,
      waterRepo: waterRepo ?? resolvedDeps.waterRepo,
      notificationService: notificationService ?? resolvedDeps.notificationService,
      biometricService: biometricService ?? resolvedDeps.biometricService,
      scheduleService: scheduleService ?? resolvedDeps.scheduleService,
      vibrationService: vibrationService ?? resolvedDeps.vibrationService,
      enableNotificationScheduling: enableNotificationScheduling,
      initialSettings: initialSettings ?? const UserSettings(),
      isCleanSlate: isCleanSlate,
      initialStep: initialStep,
    );
  }

  // --- Getters ---
  int get currentStep => _currentStep;
  UserSettings get settings => _workingSettings;
  Medicine? get firstMedicine => _firstMedicine;
  List<Medicine> get stagedMedicines => List.unmodifiable(_stagedMedicines);
  bool get logFirstGlass => _logFirstGlass;
  bool get isLoading => _isLoading;
  bool get isNotificationGranted => _isNotificationGranted;
  bool get canScheduleExactAlarms => _canScheduleExactAlarms;
  bool get isBiometricAvailable => _isBiometricAvailable;
  bool get isUpdatingBiometricLock => _isUpdatingBiometricLock;
  String? get biometricLockError => _biometricLockError;
  bool get isFirstStep => _currentStep == 0;
  bool get isLastStep => _currentStep == lastStep;

  bool get isCustomMedicineExpanded => _isCustomMedicineExpanded;
  String get customMedicineName => _customMedicineName;
  String get customDosage => _customDosage;
  String get customUnit => _customUnit;
  String get customFormat => _customFormat;
  String get customScheduledTime => _customScheduledTime;
  String get customFoodTiming => _customFoodTiming;
  int get customStock => _customStock;
  int get customRefillThreshold => _customRefillThreshold;
  bool get customIsCritical => _customIsCritical;
  String? get customNameError => _customNameError;
  String? get customDosageError => _customDosageError;

  /// Validation warnings when user routine wake, meals, or sleep overlap or invert.
  List<String> get circadianValidationIssues =>
      _schedule.validateCircadianOrder(_workingSettings).validationIssues;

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

  void playSelectionHaptic() => _vibration.selection();

  // --- Wizard Step Navigation ---
  void nextStep() {
    if (_currentStep < lastStep) {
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
    final target = step.clamp(0, lastStep);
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

  void updateContainerSizes({int? smallMl, int? mediumMl, int? largeMl}) {
    _workingSettings = _workingSettings.copyWith(
      waterContainerSmallMl: smallMl?.clamp(50, 1500),
      waterContainerMediumMl: mediumMl?.clamp(50, 1500),
      waterContainerLargeMl: largeMl?.clamp(50, 1500),
    );
    _safeNotify();
  }

  void setLogFirstGlass(bool value) {
    _logFirstGlass = value;
    _safeNotify();
  }

  void addStagedMedicine(Medicine medicine) {
    final idx = _stagedMedicines.indexWhere((m) => m.id == medicine.id);
    if (idx >= 0) {
      _stagedMedicines[idx] = medicine;
    } else {
      _stagedMedicines.add(medicine);
    }
    _safeNotify();
  }

  void addStagedMedicines(List<Medicine> medicines) {
    for (final med in medicines) {
      final idx = _stagedMedicines.indexWhere((m) => m.id == med.id);
      if (idx >= 0) {
        _stagedMedicines[idx] = med;
      } else {
        _stagedMedicines.add(med);
      }
    }
    _safeNotify();
  }

  void removeStagedMedicine(String id) {
    _stagedMedicines.removeWhere((m) => m.id == id);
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
  Future<bool> updateBiometricLock(bool enabled) async {
    _biometricLockError = null;
    if (!enabled) {
      _workingSettings = _workingSettings.copyWith(biometricLockEnabled: false);
      _safeNotify();
      return true;
    }

    if (_isUpdatingBiometricLock) {
      return _workingSettings.biometricLockEnabled;
    }

    _isUpdatingBiometricLock = true;
    _safeNotify();
    try {
      final available = await _biometrics.isAvailable();
      if (!available) {
        _isBiometricAvailable = false;
        _biometricLockError =
            'no biometric or device lock is configured on this device.';
        return false;
      }

      final result = await _biometrics.authenticateWithStatus(
        reason: 'enable biometric vault lock',
      );
      if (!result.success) {
        _isBiometricAvailable = result.status != BiometricAuthStatus.unavailable;
        _biometricLockError =
            result.message ?? 'biometric authentication failed.';
        return false;
      }

      _isBiometricAvailable = true;
      _workingSettings = _workingSettings.copyWith(biometricLockEnabled: true);
      return true;
    } finally {
      _isUpdatingBiometricLock = false;
      _safeNotify();
    }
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
    if (medicine == null) {
      _isCustomMedicineExpanded = false;
      _customNameError = null;
      _customDosageError = null;
    }
    _safeNotify();
  }

  void selectPresetMedicine(Medicine preset) {
    _isCustomMedicineExpanded = false;
    _customNameError = null;
    _customDosageError = null;
    _firstMedicine = preset;
    _safeNotify();
  }

  void toggleCustomMedicineExpanded() {
    _isCustomMedicineExpanded = !_isCustomMedicineExpanded;
    if (_isCustomMedicineExpanded) {
      _stageCustomMedicine();
    } else {
      _safeNotify();
    }
  }

  void updateCustomMedicineFields({
    String? name,
    String? dosage,
    String? unit,
    String? format,
    String? scheduledTime,
    String? foodTiming,
    int? stock,
    int? refillThreshold,
    bool? isCritical,
  }) {
    if (name != null) _customMedicineName = name;
    if (dosage != null) _customDosage = dosage;
    if (unit != null) _customUnit = unit;
    if (format != null) _customFormat = format;
    if (scheduledTime != null) _customScheduledTime = scheduledTime;
    if (foodTiming != null) _customFoodTiming = foodTiming;
    if (stock != null) {
      _customStock = stock.clamp(1, 365);
      if (_customRefillThreshold > _customStock) {
        _customRefillThreshold = _customStock;
      }
    }
    if (refillThreshold != null) {
      _customRefillThreshold = refillThreshold.clamp(1, _customStock);
    }
    if (isCritical != null) _customIsCritical = isCritical;
    if (_isCustomMedicineExpanded) {
      _stageCustomMedicine();
    } else {
      _safeNotify();
    }
  }

  bool _isValidPositiveNumber(String raw) {
    final parsed = double.tryParse(raw.trim());
    return parsed != null && parsed.isFinite && parsed > 0;
  }

  void _stageCustomMedicine() {
    final trimmedName = _customMedicineName.trim();
    final trimmedDosage = _customDosage.trim();

    _customNameError = trimmedName.isEmpty ? 'Medicine name is required' : null;
    _customDosageError =
        !_isValidPositiveNumber(trimmedDosage) ? 'Enter positive number' : null;

    if (_customNameError != null || _customDosageError != null) {
      _firstMedicine = null;
      _safeNotify();
      return;
    }

    _customMedicineId ??= _uuid.v4();
    final clampedThreshold = _customRefillThreshold.clamp(1, _customStock);
    _firstMedicine = Medicine(
      id: _customMedicineId!,
      name: trimmedName,
      dosage: trimmedDosage,
      unit: _customUnit,
      format: _customFormat,
      scheduledTime: _customScheduledTime,
      foodTiming: _customFoodTiming,
      frequency: 'daily',
      currentStock: _customStock,
      refillThreshold: clampedThreshold,
      totalQuantity: _customStock,
      isActive: true,
      isCritical: _customIsCritical,
      createdAt: DateTime.now(),
    );
    _safeNotify();
  }

  /// Validates pending custom medicine inputs before finishing onboarding.
  bool validateForCompletion() {
    if (_isCustomMedicineExpanded) {
      _stageCustomMedicine();
      return _customNameError == null && _customDosageError == null;
    }
    return true;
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

      final allMeds = <Medicine>[
        ?_firstMedicine,
        ..._stagedMedicines,
      ];

      if (isReplay) {
        await _settingsRepo.saveSettings(finalSettings);
        final seenIds = <String>{};
        for (final med in allMeds) {
          if (seenIds.add(med.id)) {
            await _medicineRepo.addMedicine(med);
          }
        }
      } else {
        await _settingsRepo.completeOnboarding(
          finalSettings,
          isCleanSlate: isCleanSlate,
          firstMedicine: _firstMedicine,
          initialMedicines: _stagedMedicines,
        );
      }

      if (_logFirstGlass) {
        await _waterRepo.logWater(
          finalSettings.waterContainerMediumMl,
          mealContext: 'glass',
        );
      }

      // Schedule all notification cadences safely (skip in test environment to avoid timer leakage).
      final shouldSchedule =
          _enableNotificationsOverride ?? !RuntimePlatform.isTestEnvironment;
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
