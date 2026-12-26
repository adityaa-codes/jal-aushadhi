import 'package:flutter/foundation.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/services/hydration_schedule_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/use_cases/log_water_use_case.dart';
import '../../../../domain/use_cases/update_settings_use_case.dart';

typedef CadenceSlot = SmartHydrationSlot;

/// Manages hydration progress, 7-day trend history, and cutoff-aware circadian slot caching.
class WaterViewModel extends ChangeNotifier {
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;
  final HydrationScheduleService _schedule;
  final WidgetSyncService _widgetSync;
  final VibrationService _vibration;
  final LogWaterUseCase _logWaterUseCase;
  final UpdateSettingsUseCase _updateSettingsUseCase;
  final DateTime Function() _clock;

  UserSettings _settings = const UserSettings();
  int _todayTotalMl = 0;
  List<WaterLog> _todayLogs = [];
  List<DailyIntakePoint> _weeklyPoints = [];
  List<CadenceSlot>? _cachedSlots;
  DateTime? _cachedSlotsDay;
  DateTime? _nextSlotCutoffAt;
  DateTime? _pendingCustomLogTime;
  String? _errorMessage;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _disposed = false;

  WaterViewModel._({
    required WaterRepository waterRepo,
    required SettingsRepository settingsRepo,
    required HydrationScheduleService scheduleService,
    required WidgetSyncService widgetSyncService,
    required VibrationService vibrationService,
    required LogWaterUseCase logWaterUseCase,
    required UpdateSettingsUseCase updateSettingsUseCase,
    required DateTime Function() clock,
  })  : _waterRepo = waterRepo,
        _settingsRepo = settingsRepo,
        _schedule = scheduleService,
        _widgetSync = widgetSyncService,
        _vibration = vibrationService,
        _logWaterUseCase = logWaterUseCase,
        _updateSettingsUseCase = updateSettingsUseCase,
        _clock = clock;

  factory WaterViewModel({
    AppDependencies? dependencies,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
    HydrationScheduleService? scheduleService,
    NotificationService? notificationService,
    WidgetSyncService? widgetSyncService,
    VibrationService? vibrationService,
    LogWaterUseCase? logWaterUseCase,
    UpdateSettingsUseCase? updateSettingsUseCase,
    DateTime Function()? clock,
  }) {
    final resolvedDeps = dependencies ?? AppDependencies.legacyBridge();
    final resolvedWater = waterRepo ?? resolvedDeps.waterRepo;
    final resolvedSettings = settingsRepo ?? resolvedDeps.settingsRepo;
    final resolvedNotif = notificationService ?? resolvedDeps.notificationService;
    final resolvedWidgets = widgetSyncService ?? resolvedDeps.widgetSyncService;
    final resolvedVibration = vibrationService ?? resolvedDeps.vibrationService;
    return WaterViewModel._(
      waterRepo: resolvedWater,
      settingsRepo: resolvedSettings,
      scheduleService: scheduleService ?? resolvedDeps.scheduleService,
      widgetSyncService: resolvedWidgets,
      vibrationService: resolvedVibration,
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
            medRepo: resolvedDeps.medicineRepo,
            notificationService: resolvedNotif,
            widgetSyncService: resolvedWidgets,
          ),
      clock: clock ?? DateTime.now,
    );
  }

  UserSettings get settings => _settings;
  int get todayTotalMl => _todayTotalMl;
  List<WaterLog> get todayLogs => _todayLogs;
  List<DailyIntakePoint> get weeklyPoints => _weeklyPoints;
  DateTime? get pendingCustomLogTime => _pendingCustomLogTime;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;

  /// Effective daily target taking into account any custom override.
  int get targetMl => _settings.effectiveDailyTargetMl;
  int get dailyTargetMl => targetMl;
  int get remainingMl => remainingTargetMl;
  int get remainingTargetMl =>
      (_settings.effectiveDailyTargetMl - _todayTotalMl)
          .clamp(0, _settings.effectiveDailyTargetMl);

  double get progressFraction =>
      targetMl > 0 ? (_todayTotalMl / targetMl).clamp(0.0, 1.0) : 0.0;
  double get progressPercentage => progressFraction;
  double get weeklyAverageMl => _weeklyPoints.isEmpty
      ? 0.0
      : (_weeklyPoints.fold<int>(0, (sum, p) => sum + p.totalMl) /
            _weeklyPoints.length);

  bool get isBehindPace {
    final missed = dynamicCadenceSlots.where((s) => s.isMissed).length;
    return missed > 0 && remainingTargetMl > 0;
  }

  int get missedSlotsCount => dynamicCadenceSlots.where((s) => s.isMissed).length;
  int get activeSlotsCount => dynamicCadenceSlots
      .where((s) => !s.isBuffer && !s.isLogged && !s.isMissed)
      .length;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void setPendingCustomLogTime(DateTime? timestamp) {
    _pendingCustomLogTime = timestamp;
    _safeNotify();
  }

  void clearPendingCustomLogTime() {
    if (_pendingCustomLogTime == null) return;
    _pendingCustomLogTime = null;
    _safeNotify();
  }

  Future<void> loadWaterData() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait<Object?>([
        _settingsRepo.getSettings(),
        _waterRepo.getTodayTotalMl(),
        _waterRepo.getTodayLogs(),
        _waterRepo.getPast7DaysIntake(),
      ]);
      _settings = results[0]! as UserSettings;
      _todayTotalMl = results[1]! as int;
      _todayLogs = results[2]! as List<WaterLog>;
      _weeklyPoints = results[3]! as List<DailyIntakePoint>;
      _cachedSlots = null;
      _nextSlotCutoffAt = null;
      _hasLoaded = true;
      await _widgetSync.syncWidgets();
    } catch (e, st) {
      _errorMessage = 'failed to load hydration data: $e';
      if (kDebugMode) {
        debugPrint('WATER LOAD ERROR: $e\n$st');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<WaterLog?> logWater(
    int amountMl, {
    String mealContext = 'interval',
    DateTime? timestamp,
  }) async {
    final effectiveTimestamp = timestamp ?? _pendingCustomLogTime;
    _pendingCustomLogTime = null;
    final log = await _logWaterUseCase.logWater(
      amountMl,
      mealContext: mealContext,
      timestamp: effectiveTimestamp,
      cachedSettings: _settings,
    );
    if (log != null) {
      _cachedSlots = null;
      _nextSlotCutoffAt = null;
      await loadWaterData();
    } else {
      _safeNotify();
    }
    return log;
  }

  Future<void> deleteWaterLog(String id) async {
    await _logWaterUseCase.deleteWaterLog(id, cachedSettings: _settings);
    _cachedSlots = null;
    _nextSlotCutoffAt = null;
    await loadWaterData();
  }

  /// Persists updated hydration goal, container sizes, or meal/sleep cadence settings.
  Future<void> saveSettings(UserSettings next) async {
    _settings = next;
    _cachedSlots = null;
    _nextSlotCutoffAt = null;
    _safeNotify();
    await _updateSettingsUseCase.execute(next, rescheduleMedicines: false);
    await loadWaterData();
  }

  void playSelectionHaptic() => _vibration.selection();

  /// Checks whether a given [DateTime] falls within any meal pause buffer window.
  bool isMealPause(DateTime dt) => _schedule.isMealPause(dt, _settings);

  /// Dynamically generates meal-aware water cadence slots, invalidating across day or cutoff boundaries.
  List<CadenceSlot> get dynamicCadenceSlots {
    final now = _clock();
    final todayKey = DateTime(now.year, now.month, now.day);
    final cutoffExpired =
        _nextSlotCutoffAt != null && !now.isBefore(_nextSlotCutoffAt!);
    if (_cachedSlots != null &&
        _cachedSlotsDay == todayKey &&
        !cutoffExpired) {
      return _cachedSlots!;
    }
    final slots = generateSchedule(referenceDate: now);
    _cachedSlots = slots;
    _cachedSlotsDay = todayKey;
    _nextSlotCutoffAt = _computeNextCutoff(slots, now);
    return slots;
  }

  DateTime? _computeNextCutoff(List<CadenceSlot> slots, DateTime now) {
    DateTime? earliest;
    for (final slot in slots) {
      if (slot.isBuffer || slot.isLogged || slot.isMissed) continue;
      final cutoff = slot.scheduledAt.add(const Duration(minutes: 30));
      if (cutoff.isAfter(now) && (earliest == null || cutoff.isBefore(earliest))) {
        earliest = cutoff;
      }
    }
    return earliest;
  }

  List<CadenceSlot> generateSchedule({DateTime? referenceDate}) {
    final now = referenceDate ?? _clock();
    return _schedule.generateSchedule(
      settings: _settings,
      todayLogs: _todayLogs,
      referenceDate: now,
    );
  }
}
