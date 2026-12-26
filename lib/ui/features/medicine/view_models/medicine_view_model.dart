import 'package:flutter/foundation.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/use_cases/log_dose_use_case.dart';
import '../../../../domain/use_cases/manage_medicine_use_case.dart';
import '../../../../domain/use_cases/undo_dose_use_case.dart';

/// Manages medication inventory, weekly adherence, dose actions, and haptic helpers.
class MedicineViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final VibrationService _vibration;
  final LogDoseUseCase _logDoseUseCase;
  final UndoDoseUseCase _undoDoseUseCase;
  final ManageMedicineUseCase _manageMedicineUseCase;

  MedicineViewModel._({
    required MedicineRepository medRepo,
    required VibrationService vibrationService,
    required LogDoseUseCase logDoseUseCase,
    required UndoDoseUseCase undoDoseUseCase,
    required ManageMedicineUseCase manageMedicineUseCase,
  })  : _medRepo = medRepo,
        _vibration = vibrationService,
        _logDoseUseCase = logDoseUseCase,
        _undoDoseUseCase = undoDoseUseCase,
        _manageMedicineUseCase = manageMedicineUseCase;

  factory MedicineViewModel({
    AppDependencies? dependencies,
    MedicineRepository? medRepo,
    SettingsRepository? settingsRepo,
    NotificationService? notificationService,
    VibrationService? vibrationService,
    LogDoseUseCase? logDoseUseCase,
    UndoDoseUseCase? undoDoseUseCase,
    ManageMedicineUseCase? manageMedicineUseCase,
  }) {
    final resolvedDeps = dependencies ?? AppDependencies.legacyBridge();
    final resolvedMed = medRepo ?? resolvedDeps.medicineRepo;
    final resolvedSettings = settingsRepo ?? resolvedDeps.settingsRepo;
    final resolvedNotif = notificationService ?? resolvedDeps.notificationService;
    final resolvedVibration = vibrationService ?? resolvedDeps.vibrationService;
    return MedicineViewModel._(
      medRepo: resolvedMed,
      vibrationService: resolvedVibration,
      logDoseUseCase: logDoseUseCase ?? LogDoseUseCase(medRepo: resolvedMed),
      undoDoseUseCase: undoDoseUseCase ?? UndoDoseUseCase(medRepo: resolvedMed),
      manageMedicineUseCase: manageMedicineUseCase ??
          ManageMedicineUseCase(
            medRepo: resolvedMed,
            settingsRepo: resolvedSettings,
            notificationService: resolvedNotif,
          ),
    );
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoaded = false;
  bool get hasLoaded => _hasLoaded;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<Medicine> _medicines = [];
  List<Medicine> get medicines => _medicines;

  List<DoseLog> _todayDoseLogs = [];
  List<DoseLog> get todayDoseLogs => _todayDoseLogs;

  Map<String, dynamic> _adherence = {'score': null, 'taken': 0, 'snoozed': 0, 'skipped': 0};
  Map<String, dynamic> get adherence => _adherence;

  List<Medicine> get activeLowStockMedicines =>
      _medicines.where((m) => m.isActive && m.isLowStock).toList();

  List<Medicine> get lowStockMedicines => activeLowStockMedicines;

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  DoseLog? getTodayDoseStatus(String medicineId) {
    for (final log in _todayDoseLogs) {
      if (log.medicineId == medicineId) return log;
    }
    return null;
  }

  List<DoseLog> getTodayDoseLogsFor(String medicineId) =>
      _todayDoseLogs.where((l) => l.medicineId == medicineId).toList();

  Future<void> loadMedicines() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait<Object?>([
        _medRepo.getMedicines(),
        _medRepo.getTodayDoseLogs(),
        _medRepo.getWeeklyAdherence(),
      ]);
      _medicines = results[0]! as List<Medicine>;
      _todayDoseLogs = results[1]! as List<DoseLog>;
      _adherence = results[2]! as Map<String, dynamic>;
      _hasLoaded = true;
    } catch (e, st) {
      _errorMessage = 'failed to load medications: $e';
      if (kDebugMode) {
        debugPrint('MEDICINE LOAD ERROR: $e\n$st');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Returns all recorded dose logs so detail mosaic strips and doctor PDF ranges stay accurate.
  Future<List<DoseLog>> getAllDoseLogs() => _medRepo.getAllDoseLogs();

  /// Computes adherence summary across an arbitrary trailing [days] window (`7`, `30`, or `90`).
  Future<Map<String, dynamic>> getAdherenceForDays(int days) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year, today.month, today.day - (days - 1));
    final allLogs = await _medRepo.getAllDoseLogs();
    final rangeLogs = allLogs.where((l) => !l.timestamp.isBefore(start)).toList();
    final taken = rangeLogs.where((l) => l.action.toLowerCase() == 'taken').length;
    final snoozed = rangeLogs.where((l) => l.action.toLowerCase() == 'snooze').length;
    final skipped = rangeLogs.where((l) => l.action.toLowerCase() == 'skip').length;
    final skipReasons = <String, int>{};
    for (final log in rangeLogs) {
      if (log.action.toLowerCase() == 'skip' &&
          log.notes != null &&
          log.notes!.trim().isNotEmpty) {
        final key = log.notes!.trim().toLowerCase();
        skipReasons[key] = (skipReasons[key] ?? 0) + 1;
      }
    }
    final denom = taken + skipped;
    final score = denom > 0 ? ((taken / denom) * 100).round() : null;
    return {
      'score': score,
      'taken': taken,
      'snoozed': snoozed,
      'skipped': skipped,
      'skipReasons': skipReasons,
      'days': days,
      'logs': rangeLogs,
    };
  }

  Future<void> toggleDose(
    Medicine med,
    String action, {
    int snoozeMinutes = 30,
    int? slotIndex,
  }) async {
    await _logDoseUseCase.toggleDose(
      med,
      action,
      snoozeMinutes: snoozeMinutes,
      slotIndex: slotIndex,
    );
    await loadMedicines();
  }

  bool isUndoing(String logId) => _undoDoseUseCase.isInFlight(logId);

  Future<bool> undoDose(String logId) async {
    final deleted = await _undoDoseUseCase.execute(logId);
    if (deleted) {
      await loadMedicines();
    }
    return deleted;
  }

  Future<void> addMedicine(Medicine med) async {
    await _manageMedicineUseCase.addMedicine(med);
    await loadMedicines();
  }

  /// Updates an existing prescription and refreshes its local notification and refill alert schedule.
  Future<void> updateMedicine(Medicine med) async {
    await _manageMedicineUseCase.updateMedicine(med);
    await loadMedicines();
  }

  Future<void> toggleActive(Medicine med) async {
    await _manageMedicineUseCase.toggleActive(med);
    await loadMedicines();
  }

  Future<void> refill(Medicine med, int count) async {
    await _manageMedicineUseCase.refillStock(med, count);
    await loadMedicines();
  }

  Future<void> deleteMedicine(String id) async {
    await _manageMedicineUseCase.deleteMedicine(id);
    await loadMedicines();
  }

  void playSelectionHaptic() => _vibration.selection();

  void playSuccessHaptic() => _vibration.success();

  void playAlertHaptic() => _vibration.alert();
}
