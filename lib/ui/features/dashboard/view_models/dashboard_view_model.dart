import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show ThemeMode;
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../core/theme/theme_controller.dart';

class DashboardViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;
  final NotificationService? _notificationService;
  final WidgetSyncService? _widgetSyncService;

  DashboardViewModel({
    MedicineRepository? medRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
    NotificationService? notificationService,
    WidgetSyncService? widgetSyncService,
  })  : _medRepo = medRepo ?? MedicineRepository(),
        _waterRepo = waterRepo ?? WaterRepository(),
        _settingsRepo = settingsRepo ?? SettingsRepository(),
        _notificationService = notificationService,
        _widgetSyncService = widgetSyncService;

  NotificationService get _notifications => _notificationService ?? NotificationService.instance;
  WidgetSyncService get _widgetSync => _widgetSyncService ?? WidgetSyncService.instance;

  MedicineRepository get medRepo => _medRepo;
  WaterRepository get waterRepo => _waterRepo;
  SettingsRepository get settingsRepo => _settingsRepo;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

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

  List<DoseLog> _todayDoseLogs = [];
  List<DoseLog> get todayDoseLogs => _todayDoseLogs;

  List<WaterLog> _todayWaterLogs = [];
  List<WaterLog> get todayWaterLogs => _todayWaterLogs;

  int get dailyTargetMl => _settings.effectiveDailyTargetMl;
  double get waterProgress => dailyTargetMl > 0 ? (_todayWaterMl / dailyTargetMl).clamp(0.0, 1.0) : 0.0;
  int get remainingWaterMl => (dailyTargetMl - _todayWaterMl).clamp(0, dailyTargetMl);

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
    _safeNotify();

    try {
      _settings = await _settingsRepo.getSettings();
      if (ThemeController.instance.themeMode == ThemeMode.system) {
        if (_settings.themeMode == 'light') {
          ThemeController.instance.setMode(ThemeMode.light);
        } else if (_settings.themeMode == 'dark') {
          ThemeController.instance.setMode(ThemeMode.dark);
        }
      }
      _todayWaterMl = await _waterRepo.getTodayTotalMl();
      _allMeds = await _medRepo.getMedicines();
      _todayDoseLogs = await _medRepo.getTodayDoseLogs();
      _todayWaterLogs = await _waterRepo.getTodayLogs();
    } catch (e, st) {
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

  Future<void> toggleDose(Medicine med, String action) async {
    await _medRepo.toggleDose(med, action);
    await loadDashboard();
  }

  Future<void> takeDose(Medicine med) async {
    await _medRepo.takeDose(med);
    await loadDashboard();
  }

  Future<void> snoozeDose(Medicine med, {int minutes = 15}) async {
    await _medRepo.snoozeDose(med, minutes: minutes);
    await loadDashboard();
  }

  Future<void> skipDose(Medicine med, {String? reason}) async {
    await _medRepo.skipDose(med, reason: reason);
    await loadDashboard();
  }

  Future<void> undoDose(Medicine med) async {
    final status = getTodayDoseStatus(med.id);
    if (status != null) {
      await _medRepo.undoDose(med, status);
      await loadDashboard();
    }
  }

  Future<void> deleteDoseLogById(
    String logId, {
    String? medicineId,
    String? action,
    String? notes,
  }) async {
    await _medRepo.deleteDoseLog(
      logId,
      medicineId: medicineId,
      action: action,
      notes: notes,
    );
    await loadDashboard();
  }

  Future<void> addMedicine(Medicine med) async {
    await _medRepo.addMedicine(med);
    if (med.isActive) {
      await _notifications.scheduleMedicineReminder(med, soundEnabled: _settings.soundEnabled);
    }
    await loadDashboard();
  }

  Future<WaterLog> quickAddWater(int amountMl, {String mealContext = 'interval', DateTime? timestamp}) async {
    final log = await _waterRepo.logWater(amountMl, mealContext: mealContext, timestamp: timestamp);
    await loadDashboard();
    await _notifications.scheduleAllWaterCadence(_settings, _todayWaterLogs);
    await _widgetSync.syncWidgets();
    return log;
  }

  Future<void> toggleTheme({bool? isCurrentlyDark}) async {
    final currentlyDark = isCurrentlyDark ?? ThemeController.instance.isDarkMode;
    final nextMode = currentlyDark ? ThemeMode.light : ThemeMode.dark;
    ThemeController.instance.setMode(nextMode);
    final updated = _settings.copyWith(
      themeMode: nextMode == ThemeMode.light ? 'light' : 'dark',
    );
    _settings = updated;
    await _settingsRepo.saveSettings(updated);
    _safeNotify();
  }

  Future<void> deleteWaterLog(String id) async {
    await _waterRepo.deleteWaterLog(id);
    await loadDashboard();
    await _notifications.scheduleAllWaterCadence(_settings, _todayWaterLogs);
    await _widgetSync.syncWidgets();
  }

  Future<List<DoseLog>> getAllDoseLogs() => _medRepo.getAllDoseLogs();
  Future<List<WaterLog>> getAllWaterLogs() => _waterRepo.getAllLogs();
}
