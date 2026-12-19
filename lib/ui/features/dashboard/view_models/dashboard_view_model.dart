import 'package:flutter/foundation.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/use_cases/log_dose_use_case.dart';
import '../../../../domain/use_cases/log_water_use_case.dart';
import '../../../../domain/use_cases/manage_medicine_use_case.dart';
import '../../../../domain/use_cases/undo_dose_use_case.dart';
import '../../../../domain/use_cases/update_settings_use_case.dart';
import '../../../core/theme/theme_controller.dart';
import 'activity_log_view_model.dart';

/// Coordinates dashboard hydration, daily scheduled medicines, dose logging, and theme toggles.
class DashboardViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;
  final VibrationService _vibration;
  final ThemeController _themeController;
  final LogDoseUseCase _logDoseUseCase;
  final UndoDoseUseCase _undoDoseUseCase;
  final ManageMedicineUseCase _manageMedicineUseCase;
  final LogWaterUseCase _logWaterUseCase;
  final UpdateSettingsUseCase _updateSettingsUseCase;

  DashboardViewModel._({
    required MedicineRepository medRepo,
    required WaterRepository waterRepo,
    required SettingsRepository settingsRepo,
    required VibrationService vibrationService,
    required ThemeController themeController,
    required LogDoseUseCase logDoseUseCase,
    required UndoDoseUseCase undoDoseUseCase,
    required ManageMedicineUseCase manageMedicineUseCase,
    required LogWaterUseCase logWaterUseCase,
    required UpdateSettingsUseCase updateSettingsUseCase,
  })  : _medRepo = medRepo,
        _waterRepo = waterRepo,
        _settingsRepo = settingsRepo,
        _vibration = vibrationService,
        _themeController = themeController,
        _logDoseUseCase = logDoseUseCase,
        _undoDoseUseCase = undoDoseUseCase,
        _manageMedicineUseCase = manageMedicineUseCase,
        _logWaterUseCase = logWaterUseCase,
        _updateSettingsUseCase = updateSettingsUseCase;

  factory DashboardViewModel({
    AppDependencies? dependencies,
    MedicineRepository? medRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
    NotificationService? notificationService,
    VibrationService? vibrationService,
    WidgetSyncService? widgetSyncService,
    ThemeController? themeController,
    LogDoseUseCase? logDoseUseCase,
    UndoDoseUseCase? undoDoseUseCase,
    ManageMedicineUseCase? manageMedicineUseCase,
    LogWaterUseCase? logWaterUseCase,
    UpdateSettingsUseCase? updateSettingsUseCase,
  }) {
    final resolvedDeps = dependencies ?? AppDependencies.legacyBridge();
    final resolvedMed = medRepo ?? resolvedDeps.medicineRepo;
    final resolvedWater = waterRepo ?? resolvedDeps.waterRepo;
    final resolvedSettings = settingsRepo ?? resolvedDeps.settingsRepo;
    final resolvedNotif = notificationService ?? resolvedDeps.notificationService;
    final resolvedVibration = vibrationService ?? resolvedDeps.vibrationService;
    final resolvedWidgets = widgetSyncService ?? resolvedDeps.widgetSyncService;
    final resolvedTheme = themeController ?? resolvedDeps.themeController;
    return DashboardViewModel._(
      medRepo: resolvedMed,
      waterRepo: resolvedWater,
      settingsRepo: resolvedSettings,
      vibrationService: resolvedVibration,
      themeController: resolvedTheme,
      logDoseUseCase: logDoseUseCase ?? LogDoseUseCase(medRepo: resolvedMed),
      undoDoseUseCase: undoDoseUseCase ?? UndoDoseUseCase(medRepo: resolvedMed),
      manageMedicineUseCase: manageMedicineUseCase ??
          ManageMedicineUseCase(
            medRepo: resolvedMed,
            settingsRepo: resolvedSettings,
            notificationService: resolvedNotif,
          ),
      logWaterUseCase: logWaterUseCase ??
          LogWaterUseCase(
            waterRepo: resolvedWater,
            settingsRepo: resolvedSettings,
            notificationService: resolvedNotif,
            widgetSyncService: resolvedWidgets,
          ),
      updateSettingsUseCase: updateSettingsUseCase ??
          UpdateSettingsUseCase(
            settingsRepo: resolvedSettings,
            medRepo: resolvedMed,
            notificationService: resolvedNotif,
            widgetSyncService: resolvedWidgets,
          ),
    );
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoaded = false;
  bool get hasLoaded => _hasLoaded;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  int _todayWaterMl = 0;
  int get todayWaterMl => _todayWaterMl;

  UserSettings _settings = const UserSettings();
  UserSettings get settings => _settings;

  List<Medicine> _allMeds = [];
  List<Medicine> get allMeds => _allMeds;

  List<Medicine> get upcomingMeds {
    final now = DateTime.now();
    return _allMeds.where((m) => m.isScheduledOn(now)).toList();
  }

  List<Medicine> get activeLowStockMedicines =>
      _allMeds.where((m) => m.isActive && m.isLowStock).toList();

  List<DoseLog> _todayDoseLogs = [];
  List<DoseLog> get todayDoseLogs => _todayDoseLogs;

  List<WaterLog> _todayWaterLogs = [];
  List<WaterLog> get todayWaterLogs => _todayWaterLogs;

  int get dailyTargetMl => _settings.effectiveDailyTargetMl;
  double get waterProgress =>
      dailyTargetMl > 0 ? (_todayWaterMl / dailyTargetMl).clamp(0.0, 1.0) : 0.0;
  int get remainingWaterMl => (dailyTargetMl - _todayWaterMl).clamp(0, dailyTargetMl);
  bool get isDarkTheme => _themeController.isDarkMode;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadDashboard() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait<Object?>([
        _settingsRepo.getSettings(),
        _waterRepo.getTodayTotalMl(),
        _medRepo.getMedicines(),
        _medRepo.getTodayDoseLogs(),
        _waterRepo.getTodayLogs(),
      ]);
      _settings = results[0]! as UserSettings;
      if (_themeController.isSystemMode) {
        _themeController.setModeByName(_settings.themeMode);
      }
      _todayWaterMl = results[1]! as int;
      _allMeds = results[2]! as List<Medicine>;
      _todayDoseLogs = results[3]! as List<DoseLog>;
      _todayWaterLogs = results[4]! as List<WaterLog>;
      _hasLoaded = true;
    } catch (e, st) {
      _errorMessage = 'failed to load dashboard data: $e';
      if (kDebugMode) {
        debugPrint('DASHBOARD LOAD ERROR: $e\n$st');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  DoseLog? getTodayDoseStatus(String medicineId) {
    for (final log in _todayDoseLogs) {
      if (log.medicineId == medicineId) {
        return log;
      }
    }
    return null;
  }

  List<DoseLog> getTodayDoseLogsFor(String medicineId) =>
      _todayDoseLogs.where((l) => l.medicineId == medicineId).toList();

  Future<void> toggleDose(
    Medicine med,
    String action, {
    int snoozeMinutes = 15,
    int? slotIndex,
  }) async {
    await _logDoseUseCase.toggleDose(
      med,
      action,
      snoozeMinutes: snoozeMinutes,
      slotIndex: slotIndex,
    );
    await loadDashboard();
  }

  Future<bool> deleteDoseLogById(String logId) async {
    final deleted = await _undoDoseUseCase.execute(logId);
    if (deleted) {
      await loadDashboard();
    }
    return deleted;
  }

  Future<void> addMedicine(Medicine med) async {
    await _manageMedicineUseCase.addMedicine(
      med,
      soundEnabled: _settings.soundEnabled,
    );
    await loadDashboard();
  }

  Future<WaterLog?> quickAddWater(
    int amountMl, {
    String mealContext = 'interval',
    DateTime? timestamp,
  }) async {
    final log = await _logWaterUseCase.logWater(
      amountMl,
      mealContext: mealContext,
      timestamp: timestamp,
      cachedSettings: _settings,
    );
    if (log != null) {
      await loadDashboard();
    }
    return log;
  }

  Future<void> toggleTheme({bool? isCurrentlyDark}) async {
    final currentlyDark = isCurrentlyDark ?? _themeController.isDarkMode;
    final nextModeName = currentlyDark ? 'light' : 'dark';
    _themeController.setModeByName(nextModeName);
    final updated = _settings.copyWith(themeMode: nextModeName);
    _settings = updated;
    _safeNotify();
    await _updateSettingsUseCase.execute(updated, rescheduleMedicines: false);
  }

  Future<void> deleteWaterLog(String id) async {
    await _logWaterUseCase.deleteWaterLog(id, cachedSettings: _settings);
    await loadDashboard();
  }

  void playSelectionHaptic() => _vibration.selection();

  void playSuccessHaptic() => _vibration.success();

  void playAlertHaptic() => _vibration.alert();

  /// Creates an [ActivityLogViewModel] pre-seeded with the latest in-memory records.
  ActivityLogViewModel createActivityLogViewModel() {
    return ActivityLogViewModel(
      medRepo: _medRepo,
      waterRepo: _waterRepo,
      logWaterUseCase: _logWaterUseCase,
      undoDoseUseCase: _undoDoseUseCase,
      initialMedicines: _allMeds,
      initialDoseLogs: _todayDoseLogs,
      initialWaterLogs: _todayWaterLogs,
    );
  }
}
