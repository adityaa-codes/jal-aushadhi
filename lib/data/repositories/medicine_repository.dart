import 'package:uuid/uuid.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/medicine.dart';
import '../../domain/utils/adherence_calculator.dart';
import '../../domain/utils/calendar_date.dart';
import '../services/local_db_service.dart';
import '../services/notification_service.dart';
import '../services/widget_sync_service.dart';

class MedicineRepository {
  final LocalDbService _dbService;
  final NotificationService _notifications;
  final WidgetSyncService _widgetSync;
  final _uuid = const Uuid();
  static const AdherenceCalculator _adherenceCalculator = AdherenceCalculator();

  MedicineRepository({
    required LocalDbService dbService,
    required NotificationService notificationService,
    required WidgetSyncService widgetSyncService,
  })  : _dbService = dbService,
        _notifications = notificationService,
        _widgetSync = widgetSyncService;

  Future<List<Medicine>> getMedicines() => _dbService.getMedicines();

  Future<void> addMedicine(Medicine med) async {
    await _dbService.insertMedicine(med);
    if (med.isActive && med.isLowStock) {
      await _notifications.checkAndNotifyLowStock([med]);
    }
    await _widgetSync.syncWidgets();
  }

  Future<void> updateMedicine(Medicine med) async {
    await _dbService.updateMedicine(med);
    if (!med.isActive || !med.isLowStock) {
      await _notifications.cancelLowStockAlert(med.id);
    } else {
      await _notifications.checkAndNotifyLowStock([med]);
    }
    await _widgetSync.syncWidgets();
  }

  Future<void> deleteMedicine(String id) async {
    await _dbService.deleteMedicine(id);
    await _notifications.cancelMedicineReminder(id);
    await _widgetSync.syncWidgets();
  }

  /// Atomically toggles a dose action (`'taken'`, `'snooze'`, `'skip'`) using live DB stock.
  Future<DoseLog?> toggleDose(
    Medicine med,
    String targetAction, {
    int snoozeMinutes = 30,
    int? slotIndex,
    String? skipReason,
  }) async {
    final now = DateTime.now();
    final result = await _dbService.mutateDoseToggleTransaction(
      med: med,
      targetAction: targetAction,
      snoozeMinutes: snoozeMinutes,
      newLogId: _uuid.v4(),
      now: now,
      slotIndex: slotIndex,
      skipReason: skipReason,
    );

    if (result.effect == 'snooze') {
      await _notifications.scheduleSnoozeAlert(
        result.updatedMed ?? med,
        minutes: snoozeMinutes,
      );
    } else {
      await _notifications.cancelSnoozeAlert(med.id);
    }

    final updated = result.updatedMed;
    if (result.triggeredLowStock && updated != null) {
      await _notifications.checkAndNotifyLowStock([updated]);
    } else if (updated != null && (!updated.isLowStock || !updated.isActive)) {
      await _notifications.cancelLowStockAlert(updated.id);
    }
    await _widgetSync.syncWidgets();
    return result.activeLog;
  }

  /// Logs `'taken'` doses for multiple medicines in a routine window, returning inserted log IDs for batch undo.
  Future<List<String>> takeMultipleDoses(List<Medicine> meds) async {
    final insertedIds = <String>[];
    final lowStockAlerts = <Medicine>[];
    final now = DateTime.now();
    for (final med in meds) {
      final logId = _uuid.v4();
      final log = DoseLog(
        id: logId,
        medicineId: med.id,
        medicineName: med.name,
        dosage: med.dosage,
        unit: med.unit,
        action: 'taken',
        timestamp: now,
      );
      final res = await _dbService.insertDoseWithStockTransaction(log);
      insertedIds.add(logId);
      await _notifications.cancelSnoozeAlert(med.id);
      if (res.triggeredLowStock && res.updatedMed != null) {
        lowStockAlerts.add(res.updatedMed!);
      }
    }
    if (lowStockAlerts.isNotEmpty) {
      await _notifications.checkAndNotifyLowStock(lowStockAlerts);
    }
    if (insertedIds.isNotEmpty) {
      await _widgetSync.syncWidgets();
    }
    return insertedIds;
  }

  /// Updates an optional note (e.g., skip reason) on an existing dose log entry.
  Future<DoseLog?> updateDoseNote(String logId, String? note) =>
      _dbService.updateDoseLogNote(logId, note);

  /// Returns how many times [medId] was snoozed over the trailing [days] calendar window.
  Future<int> getRecentSnoozeCount(
    String medId, {
    int days = 7,
    DateTime? referenceTime,
  }) =>
      _dbService.getRecentSnoozeCount(
        medId,
        days: days,
        referenceTime: referenceTime,
      );

  /// Logs a `'taken'` dose atomically, deriving any `'depleted_stock'` marker from live DB stock.
  Future<void> takeDose(Medicine med) async {
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: 'taken',
      timestamp: DateTime.now(),
    );
    final res = await _dbService.insertDoseWithStockTransaction(log);
    await _notifications.cancelSnoozeAlert(med.id);
    if (res.triggeredLowStock && res.updatedMed != null) {
      await _notifications.checkAndNotifyLowStock([res.updatedMed!]);
    }
    await _widgetSync.syncWidgets();
  }

  /// Logs a `'snooze'` dose action and schedules its reminder.
  Future<void> snoozeDose(Medicine med, {int minutes = 30}) async {
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: 'snooze',
      timestamp: DateTime.now(),
      notes: 'snoozed for ${minutes}m',
    );
    await _dbService.insertDoseWithStockTransaction(log);
    await _notifications.scheduleSnoozeAlert(med, minutes: minutes);
    await _widgetSync.syncWidgets();
  }

  /// Logs a `'skip'` dose action.
  Future<void> skipDose(Medicine med, {String? reason}) async {
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: 'skip',
      timestamp: DateTime.now(),
      notes: reason,
    );
    await _dbService.insertDoseWithStockTransaction(log);
    await _notifications.cancelSnoozeAlert(med.id);
    await _widgetSync.syncWidgets();
  }

  /// Atomically undoes [log] by deleting its row and restoring stock if taken from non-depleted stock.
  Future<bool> undoDose(Medicine med, DoseLog log) async {
    return deleteDoseLog(log.id);
  }

  /// Refills medicine stock atomically and clears low-stock notifications once above threshold.
  Future<Medicine?> refillStock(Medicine med, int addedPills) async {
    if (addedPills <= 0) return null;
    final updated = await _dbService.refillMedicineStockTransaction(med.id, addedPills);
    if (updated != null && (!updated.isLowStock || !updated.isActive)) {
      await _notifications.cancelLowStockAlert(updated.id);
    }
    await _widgetSync.syncWidgets();
    return updated;
  }

  Future<List<DoseLog>> getTodayDoseLogs() => _dbService.getDoseLogs(date: DateTime.now());

  Future<List<DoseLog>> getTodayDoseLogsForMedicine(String medicineId) async {
    final todayLogs = await getTodayDoseLogs();
    return todayLogs.where((l) => l.medicineId == medicineId).toList();
  }

  Future<List<DoseLog>> getAllDoseLogs() => _dbService.getDoseLogs();

  /// Deletes [logId] atomically and restores stock only if the row existed and was deleted here.
  Future<bool> deleteDoseLog(String logId) async {
    final result = await _dbService.deleteDoseLogAndRestoreStockTransaction(logId);
    if (!result.wasDeleted) return false;

    final medId = result.medicineId;
    if (medId != null) {
      await _notifications.cancelSnoozeAlert(medId);
    }
    final updated = result.updatedMed;
    if (updated != null && (!updated.isLowStock || !updated.isActive)) {
      await _notifications.cancelLowStockAlert(updated.id);
    }
    await _widgetSync.syncWidgets();
    return true;
  }

  /// Computes 7-day adherence summary using the shared [AdherenceCalculator].
  Future<Map<String, dynamic>> getWeeklyAdherence({DateTime? referenceTime}) async {
    final now = referenceTime ?? DateTime.now();
    final today = CalendarDate.startOfDay(now);
    final weekStart = CalendarDate.addDays(today, -6);
    final tomorrow = CalendarDate.addDays(today, 1);

    final medicines = await _dbService.getMedicines();
    final logs = await _dbService.getDoseLogs();

    return _adherenceCalculator
        .calculate(
          medicines: medicines,
          doseLogs: logs,
          rangeStart: weekStart,
          rangeEndExclusive: tomorrow,
          referenceTime: now,
        )
        .toMap();
  }
}
