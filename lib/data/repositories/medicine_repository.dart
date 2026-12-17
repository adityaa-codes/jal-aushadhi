import 'package:uuid/uuid.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../services/local_db_service.dart';
import '../services/notification_service.dart';
import '../services/widget_sync_service.dart';

class MedicineRepository {
  static final MedicineRepository instance = MedicineRepository();

  final LocalDbService _dbService;
  final NotificationService? _notificationService;
  final WidgetSyncService? _widgetSyncService;
  final _uuid = const Uuid();

  MedicineRepository({
    LocalDbService? dbService,
    NotificationService? notificationService,
    WidgetSyncService? widgetSyncService,
  })  : _dbService = dbService ?? LocalDbService.instance,
        _notificationService = notificationService,
        _widgetSyncService = widgetSyncService;

  NotificationService get _notifications => _notificationService ?? NotificationService.instance;
  WidgetSyncService get _widgetSync => _widgetSyncService ?? WidgetSyncService.instance;

  Future<List<Medicine>> getMedicines() => _dbService.getMedicines();

  Future<void> addMedicine(Medicine med) async {
    await _dbService.insertMedicine(med);
    await _widgetSync.syncWidgets();
  }

  Future<void> updateMedicine(Medicine med) async {
    await _dbService.updateMedicine(med);
    await _widgetSync.syncWidgets();
  }

  Future<void> deleteMedicine(String id) async {
    await _dbService.deleteMedicine(id);
    await _widgetSync.syncWidgets();
  }

  /// Seamlessly toggles a dose action between 'taken', 'snooze', 'skip'
  /// using atomic DB stock adjustments.
  Future<void> toggleDose(Medicine med, String targetAction, {int snoozeMinutes = 15}) async {
    final now = DateTime.now();
    final result = await _dbService.mutateDoseToggleTransaction(
      med: med,
      targetAction: targetAction,
      snoozeMinutes: snoozeMinutes,
      newLogId: _uuid.v4(),
      now: now,
    );

    if (result.effect == 'snooze') {
      await _notifications.scheduleSnoozeAlert(result.updatedMed ?? med, minutes: snoozeMinutes);
    } else {
      await _notifications.cancelSnoozeAlert(med.id);
    }

    if (result.triggeredLowStock && result.updatedMed != null) {
      await _notifications.checkAndNotifyLowStock([result.updatedMed!]);
    }
    await _widgetSync.syncWidgets();
  }

  /// logs 'taken' action and decrements inventory atomically
  Future<void> takeDose(Medicine med) async {
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: 'taken',
      timestamp: DateTime.now(),
      notes: med.currentStock <= 0 ? 'depleted_stock' : null,
    );
    final res = await _dbService.insertDoseWithStockTransaction(log);
    await _notifications.cancelSnoozeAlert(med.id);
    if (res.triggeredLowStock && res.updatedMed != null) {
      await _notifications.checkAndNotifyLowStock([res.updatedMed!]);
    }
    await _widgetSync.syncWidgets();
  }

  /// logs 'snooze' action for a duration
  Future<void> snoozeDose(Medicine med, {int minutes = 15}) async {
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

  /// logs 'skip' action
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

  /// undoes a previous dose action atomically
  Future<void> undoDose(Medicine med, DoseLog log) async {
    await deleteDoseLog(
      log.id,
      medicineId: med.id,
      action: log.action,
      notes: log.notes,
    );
  }

  /// refills medicine stock atomically using current DB stock
  Future<void> refillStock(Medicine med, int addedPills) async {
    if (addedPills <= 0) return;
    await _dbService.refillMedicineStockTransaction(med.id, addedPills);
    await _widgetSync.syncWidgets();
  }

  Future<List<DoseLog>> getTodayDoseLogs() {
    return _dbService.getDoseLogs(date: DateTime.now());
  }

  Future<List<DoseLog>> getAllDoseLogs() {
    return _dbService.getDoseLogs();
  }

  Future<void> deleteDoseLog(String logId, {String? medicineId, String? action, String? notes}) async {
    final result = await _dbService.deleteDoseLogAndRestoreStockTransaction(
      logId,
      fallbackMedicineId: medicineId,
      fallbackAction: action,
      fallbackNotes: notes,
    );
    final medId = result.medicineId ?? medicineId;
    if (medId != null) {
      await _notifications.cancelSnoozeAlert(medId);
    }
    await _widgetSync.syncWidgets();
  }

  Future<Map<String, dynamic>> getWeeklyAdherence({DateTime? referenceTime}) async {
    final now = referenceTime ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = today.subtract(const Duration(days: 6));

    final medicines = await _dbService.getMedicines();
    final logs = await _dbService.getDoseLogs();

    final recentLogs = logs.where((l) => !l.timestamp.isBefore(weekStart)).toList();
    final taken = recentLogs.where((l) => l.action.toLowerCase() == 'taken').length;
    final snoozed = recentLogs.where((l) => l.action.toLowerCase() == 'snooze').length;
    final skipped = recentLogs.where((l) => l.action.toLowerCase() == 'skip').length;

    // Index finalized dose actions ('taken' or 'skip') by med+date so unlogged
    // past/due scheduled doses count as missed in the adherence denominator.
    final resolvedKeys = <String>{};
    for (final l in recentLogs) {
      final act = l.action.toLowerCase();
      if (act == 'taken' || act == 'skip') {
        resolvedKeys.add('${l.medicineId}|${l.timestamp.year}-${l.timestamp.month}-${l.timestamp.day}');
      }
    }

    int unloggedMissed = 0;
    for (final med in medicines) {
      if (!med.isActive || med.isAsNeeded) continue;
      final medStartDay = DateTime(med.createdAt.year, med.createdAt.month, med.createdAt.day);
      final parts = med.scheduledTime.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      for (int offset = 0; offset < 7; offset++) {
        final day = today.subtract(Duration(days: offset));
        if (day.isBefore(medStartDay) || !med.isScheduledOn(day)) continue;
        if (offset == 0) {
          final dueAt = DateTime(day.year, day.month, day.day, hour, minute);
          if (dueAt.isAfter(now)) continue;
        }
        final key = '${med.id}|${day.year}-${day.month}-${day.day}';
        if (!resolvedKeys.contains(key)) {
          unloggedMissed++;
        }
      }
    }

    final denominator = taken + skipped + unloggedMissed;
    final int? percentage = denominator > 0 ? ((taken / denominator) * 100).round() : null;

    return {
      'score': percentage,
      'taken': taken,
      'snoozed': snoozed,
      'skipped': skipped,
      'missed': unloggedMissed,
      'scheduled': denominator,
    };
  }
}
