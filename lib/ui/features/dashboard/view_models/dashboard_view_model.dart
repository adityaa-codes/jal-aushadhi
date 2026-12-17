import 'package:flutter/foundation.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/water_log.dart';
import '../../../../domain/models/user_settings.dart';

class DashboardViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;

  DashboardViewModel({
    MedicineRepository? medRepo,
    WaterRepository? waterRepo,
    SettingsRepository? settingsRepo,
  })  : _medRepo = medRepo ?? MedicineRepository(),
        _waterRepo = waterRepo ?? WaterRepository(),
        _settingsRepo = settingsRepo ?? SettingsRepository();

  MedicineRepository get medRepo => _medRepo;
  WaterRepository get waterRepo => _waterRepo;
  SettingsRepository get settingsRepo => _settingsRepo;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  int _todayWaterMl = 0;
  int get todayWaterMl => _todayWaterMl;

  UserSettings _settings = const UserSettings();
  UserSettings get settings => _settings;

  List<Medicine> _upcomingMeds = [];
  List<Medicine> get upcomingMeds => _upcomingMeds;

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
      _todayWaterMl = await _waterRepo.getTodayTotalMl();
      _upcomingMeds = await _medRepo.getMedicines();
      _todayDoseLogs = await _medRepo.getTodayDoseLogs();
      _todayWaterLogs = await _waterRepo.getTodayLogs();
    } catch (e, st) {
      if (kDebugMode) {
        print('DASHBOARD LOAD ERROR: $e\n$st');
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

  Future<void> addMedicine(Medicine med) async {
    await _medRepo.addMedicine(med);
    await loadDashboard();
  }

  Future<WaterLog> quickAddWater(int amountMl, {String mealContext = 'interval', DateTime? timestamp}) async {
    final log = await _waterRepo.logWater(amountMl, mealContext: mealContext, timestamp: timestamp);
    await loadDashboard();
    return log;
  }

  Future<void> deleteWaterLog(String id) async {
    await _waterRepo.deleteWaterLog(id);
    await loadDashboard();
  }

  Future<List<DoseLog>> getAllDoseLogs() => _medRepo.getAllDoseLogs();
  Future<List<WaterLog>> getAllWaterLogs() => _waterRepo.getAllLogs();
}
