import 'package:flutter/foundation.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/hydration_schedule_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/models/user_settings.dart';

class CadenceSlot {
  final String label; // e.g. 'wake-up', 'pre-breakfast', 'mid-morning', 'pre-lunch', etc.
  final String scheduledTime; // "07:00"
  final int recommendedMl;
  final bool isBuffer;
  final String? bufferLabel;
  final bool isLogged;
  final WaterLog? matchedLog;
  final bool isCurrent;
  final bool isMissed;
  final bool isCatchUp;
  final String note;

  const CadenceSlot({
    required this.label,
    required this.scheduledTime,
    required this.recommendedMl,
    this.isBuffer = false,
    this.bufferLabel,
    this.isLogged = false,
    this.matchedLog,
    this.isCurrent = false,
    this.isMissed = false,
    this.isCatchUp = false,
    this.note = '',
  });
}

class WaterViewModel extends ChangeNotifier {
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;

  UserSettings _settings = const UserSettings();
  int _todayTotalMl = 0;
  List<WaterLog> _todayLogs = [];
  List<DailyIntakePoint> _weeklyPoints = [];
  bool _isLoading = false;
  bool _disposed = false;

  WaterViewModel({
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
  })  : _waterRepo = waterRepo ?? WaterRepository(),
        _settingsRepo = settingsRepo ?? SettingsRepository() {
    loadWaterData();
  }

  UserSettings get settings => _settings;
  int get todayTotalMl => _todayTotalMl;
  List<WaterLog> get todayLogs => _todayLogs;
  List<DailyIntakePoint> get weeklyPoints => _weeklyPoints;
  bool get isLoading => _isLoading;

  /// Effective daily target taking into account any custom override
  int get targetMl => _settings.effectiveDailyTargetMl;
  int get dailyTargetMl => targetMl;
  int get remainingMl => remainingTargetMl;
  int get remainingTargetMl => (_settings.effectiveDailyTargetMl - todayTotalMl).clamp(0, _settings.effectiveDailyTargetMl);

  double get progressFraction => targetMl > 0 ? (_todayTotalMl / targetMl).clamp(0.0, 1.0) : 0.0;
  double get progressPercentage => progressFraction;
  double get weeklyAverageMl => _weeklyPoints.isEmpty
      ? 0.0
      : (_weeklyPoints.fold<int>(0, (sum, p) => sum + p.totalMl) / _weeklyPoints.length);

  bool get isBehindPace {
    final missed = dynamicCadenceSlots.where((s) => s.isMissed).length;
    return missed > 0 && remainingTargetMl > 0;
  }

  int get missedSlotsCount => dynamicCadenceSlots.where((s) => s.isMissed).length;
  int get activeSlotsCount => dynamicCadenceSlots.where((s) => !s.isBuffer && !s.isLogged && !s.isMissed).length;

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

  Future<void> loadWaterData() async {
    _isLoading = true;
    _safeNotify();

    try {
      _settings = await _settingsRepo.getSettings();
      _todayTotalMl = await _waterRepo.getTodayTotalMl();
      _todayLogs = await _waterRepo.getTodayLogs();
      _weeklyPoints = await _waterRepo.getPast7DaysIntake();
      // Keep home screen widgets fresh
      await WidgetSyncService.instance.syncWidgets();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<WaterLog> logWater(int amountMl, {String mealContext = 'interval', DateTime? timestamp}) async {
    final log = await _waterRepo.logWater(amountMl, mealContext: mealContext, timestamp: timestamp);
    await loadWaterData();
    await WidgetSyncService.instance.syncWidgets();
    await NotificationService.instance.scheduleAllWaterCadence(_settings, _todayLogs);
    return log;
  }

  Future<void> deleteWaterLog(String id) async {
    await _waterRepo.deleteWaterLog(id);
    await loadWaterData();
    await WidgetSyncService.instance.syncWidgets();
    await NotificationService.instance.scheduleAllWaterCadence(_settings, _todayLogs);
  }

  /// Checks whether a given DateTime falls within any meal pause buffer window (pre-meal or post-meal)
  bool isMealPause(DateTime dt) => HydrationScheduleService.instance.isMealPause(dt, _settings);

  /// dynamically generates meal-aware water cadence slots based on UserSettings and current time
  List<CadenceSlot> get dynamicCadenceSlots => generateSchedule();

  List<CadenceSlot> generateSchedule() {
    final smartSlots = HydrationScheduleService.instance.generateSchedule(
      settings: _settings,
      todayLogs: _todayLogs,
    );

    return smartSlots.map((s) => CadenceSlot(
      label: s.label,
      scheduledTime: s.scheduledTime,
      recommendedMl: s.recommendedMl,
      isBuffer: s.isBuffer,
      bufferLabel: s.bufferLabel,
      isLogged: s.isLogged,
      matchedLog: s.matchedLog,
      isCurrent: s.isCurrent,
      isMissed: s.isMissed,
      isCatchUp: s.isCatchUp,
      note: s.note,
    )).toList();
  }
}
