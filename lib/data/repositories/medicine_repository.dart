import 'package:uuid/uuid.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../services/local_db_service.dart';
import '../services/notification_service.dart';
import '../services/widget_sync_service.dart';

class MedicineRepository {
  static final MedicineRepository instance = MedicineRepository();

  final LocalDbService _dbService;
  final _uuid = const Uuid();

  MedicineRepository({LocalDbService? dbService}) : _dbService = dbService ?? LocalDbService.instance;

  Future<List<Medicine>> getMedicines() => _dbService.getMedicines();

  Future<void> addMedicine(Medicine med) async {
    await _dbService.insertMedicine(med);
    await WidgetSyncService.instance.syncWidgets();
  }

  Future<void> updateMedicine(Medicine med) async {
    await _dbService.updateMedicine(med);
    await WidgetSyncService.instance.syncWidgets();
  }

  Future<void> deleteMedicine(String id) async {
    await _dbService.deleteMedicine(id);
    await WidgetSyncService.instance.syncWidgets();
  }

  /// Seamlessly toggles a dose action between 'taken', 'snooze', 'skip'
  /// If the medicine already has [targetAction] logged today, it untoggles (undoes/clears it).
  /// If it has a different action logged today, it switches to [targetAction] and adjusts stock.
  /// If no action was logged today, it logs [targetAction] and adjusts stock.
  Future<void> toggleDose(Medicine med, String targetAction, {int snoozeMinutes = 15}) async {
    final todayLogs = await getTodayDoseLogs();
    final existingIndex = todayLogs.indexWhere((l) => l.medicineId == med.id);
    final existing = existingIndex != -1 ? todayLogs[existingIndex] : null;

    if (existing != null) {
      if (existing.action.toLowerCase() == targetAction.toLowerCase()) {
        // Special case: If user taps snooze again, extend snooze rather than untoggling
        if (targetAction.toLowerCase() == 'snooze') {
          final updatedLog = DoseLog(
            id: existing.id,
            medicineId: med.id,
            medicineName: med.name,
            dosage: med.dosage,
            unit: med.unit,
            action: 'snooze',
            timestamp: DateTime.now(),
            notes: 'snoozed ${snoozeMinutes}m',
          );
          await _dbService.updateDoseLog(updatedLog);
          await NotificationService.instance.scheduleSnoozeAlert(med, minutes: snoozeMinutes);
          await WidgetSyncService.instance.syncWidgets();
          return;
        }

        // Tapped the active toggle -> TOGGLE OFF (undo / clear)
        await _dbService.deleteDoseLog(existing.id);
        await NotificationService.instance.cancelSnoozeAlert(med.id);
        if (existing.action.toLowerCase() == 'taken') {
          if (existing.notes != 'depleted_stock') {
            final updated = med.copyWith(currentStock: med.currentStock + 1);
            await _dbService.updateMedicine(updated);
          }
        }
        await WidgetSyncService.instance.syncWidgets();
        return;
      } else {
        // Switching from one state to another (e.g. snooze -> taken, taken -> skip)
        final wasTaken = existing.action.toLowerCase() == 'taken';
        final willBeTaken = targetAction.toLowerCase() == 'taken';
        final wasDepleted = existing.notes == 'depleted_stock';
        final willBeDepleted = willBeTaken && med.currentStock <= 0;

        final updatedLog = DoseLog(
          id: existing.id,
          medicineId: med.id,
          medicineName: med.name,
          dosage: med.dosage,
          unit: med.unit,
          action: targetAction.toLowerCase(),
          timestamp: DateTime.now(),
          notes: targetAction == 'snooze'
              ? 'snoozed ${snoozeMinutes}m'
              : (willBeDepleted ? 'depleted_stock' : null),
        );
        await _dbService.updateDoseLog(updatedLog);

        if (targetAction.toLowerCase() == 'snooze') {
          await NotificationService.instance.scheduleSnoozeAlert(med, minutes: snoozeMinutes);
        } else {
          await NotificationService.instance.cancelSnoozeAlert(med.id);
        }

        if (wasTaken && !willBeTaken) {
          // Restore stock only if it was decremented
          if (!wasDepleted) {
            final updated = med.copyWith(currentStock: med.currentStock + 1);
            await _dbService.updateMedicine(updated);
          }
        } else if (!wasTaken && willBeTaken) {
          // Decrement stock
          if (med.currentStock > 0) {
            final updated = med.copyWith(currentStock: med.currentStock - 1);
            await _dbService.updateMedicine(updated);
          }
        }
        await WidgetSyncService.instance.syncWidgets();
        return;
      }
    }

    // No existing log today -> create new
    final willBeDepleted = targetAction.toLowerCase() == 'taken' && med.currentStock <= 0;
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: targetAction.toLowerCase(),
      timestamp: DateTime.now(),
      notes: targetAction == 'snooze'
          ? 'snoozed ${snoozeMinutes}m'
          : (willBeDepleted ? 'depleted_stock' : null),
    );
    await _dbService.insertDoseLog(log);

    if (targetAction.toLowerCase() == 'snooze') {
      await NotificationService.instance.scheduleSnoozeAlert(med, minutes: snoozeMinutes);
    } else {
      await NotificationService.instance.cancelSnoozeAlert(med.id);
    }

    if (targetAction.toLowerCase() == 'taken' && med.currentStock > 0) {
      final updated = med.copyWith(currentStock: med.currentStock - 1);
      await _dbService.updateMedicine(updated);
    }
    await WidgetSyncService.instance.syncWidgets();
  }

  /// logs 'taken' action and decrements inventory
  Future<void> takeDose(Medicine med) async {
    final willBeDepleted = med.currentStock <= 0;
    final log = DoseLog(
      id: _uuid.v4(),
      medicineId: med.id,
      medicineName: med.name,
      dosage: med.dosage,
      unit: med.unit,
      action: 'taken',
      timestamp: DateTime.now(),
      notes: willBeDepleted ? 'depleted_stock' : null,
    );
    await _dbService.insertDoseLog(log);

    // decrement inventory stock if positive
    if (med.currentStock > 0) {
      final updated = med.copyWith(currentStock: med.currentStock - 1);
      await _dbService.updateMedicine(updated);
    }
    await WidgetSyncService.instance.syncWidgets();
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
    await _dbService.insertDoseLog(log);
    await WidgetSyncService.instance.syncWidgets();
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
    await _dbService.insertDoseLog(log);
    await WidgetSyncService.instance.syncWidgets();
  }

  /// undoes a previous dose action
  Future<void> undoDose(Medicine med, DoseLog log) async {
    await _dbService.deleteDoseLog(log.id);
    if (log.action == 'taken' && log.notes != 'depleted_stock') {
      final updated = med.copyWith(currentStock: med.currentStock + 1);
      await _dbService.updateMedicine(updated);
    }
    await WidgetSyncService.instance.syncWidgets();
  }

  /// refills medicine stock
  Future<void> refillStock(Medicine med, int addedPills) async {
    if (addedPills <= 0) return;
    final updated = med.copyWith(
      currentStock: med.currentStock + addedPills,
      totalQuantity: med.totalQuantity < med.currentStock + addedPills
          ? med.currentStock + addedPills
          : med.totalQuantity,
    );
    await _dbService.updateMedicine(updated);
    await WidgetSyncService.instance.syncWidgets();
  }

  Future<List<DoseLog>> getTodayDoseLogs() {
    return _dbService.getDoseLogs(date: DateTime.now());
  }

  Future<List<DoseLog>> getAllDoseLogs() {
    return _dbService.getDoseLogs();
  }

  Future<void> deleteDoseLog(String logId, {String? medicineId, String? action, String? notes}) async {
    await _dbService.deleteDoseLog(logId);
    if (medicineId != null && action == 'taken' && notes != 'depleted_stock') {
      final meds = await getMedicines();
      final med = meds.cast<Medicine?>().firstWhere((m) => m?.id == medicineId, orElse: () => null);
      if (med != null) {
        final updated = med.copyWith(currentStock: med.currentStock + 1);
        await _dbService.updateMedicine(updated);
      }
    }
  }

  Future<Map<String, dynamic>> getWeeklyAdherence() async {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final logs = await _dbService.getDoseLogs();
    
    final recentLogs = logs.where((l) => l.timestamp.isAfter(weekAgo)).toList();
    final taken = recentLogs.where((l) => l.action == 'taken').length;
    final snoozed = recentLogs.where((l) => l.action == 'snooze').length;
    final skipped = recentLogs.where((l) => l.action == 'skip').length;
    final total = taken + skipped;

    final percentage = total > 0 ? ((taken / total) * 100).round() : 100;

    return {
      'score': percentage,
      'taken': taken,
      'snoozed': snoozed,
      'skipped': skipped,
    };
  }
}
