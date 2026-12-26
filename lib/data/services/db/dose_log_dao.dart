import 'package:sqflite/sqflite.dart';
import '../../../domain/models/dose_log.dart';
import '../../../domain/models/medicine.dart';
import '../../../domain/utils/calendar_date.dart';
import 'database_connection_manager.dart';

/// Transactional data access object for medication dose logs and stock mutations.
class DoseLogDao {
  const DoseLogDao(this._connectionManager);

  final DatabaseConnectionManager _connectionManager;

  /// Fetches dose logs filtered optionally by local calendar [date], ordered newest first.
  Future<List<DoseLog>> getDoseLogs({DateTime? date}) async {
    final db = await _connectionManager.database;
    if (date != null) {
      final startMs = CalendarDate.startOfDay(date).millisecondsSinceEpoch;
      final nextDayMs = CalendarDate.addDays(date, 1).millisecondsSinceEpoch;
      final maps = await db.query(
        'dose_logs',
        where: 'timestampMs >= ? AND timestampMs < ?',
        whereArgs: [startMs, nextDayMs],
        orderBy: 'timestampMs DESC',
      );
      return maps.map(DoseLog.fromMap).toList();
    }
    final maps = await db.query('dose_logs', orderBy: 'timestampMs DESC');
    return maps.map(DoseLog.fromMap).toList();
  }

  /// Atomically toggles today's dose action (supporting 1x and multi-dose 2x frequencies) and adjusts live DB stock.
  Future<({String effect, DoseLog? activeLog, Medicine? updatedMed, bool triggeredLowStock})>
      mutateDoseToggleTransaction({
    required Medicine med,
    required String targetAction,
    required int snoozeMinutes,
    required String newLogId,
    required DateTime now,
    int? slotIndex,
    String? skipReason,
  }) async {
    final db = await _connectionManager.database;
    final normalizedAction = targetAction.trim().toLowerCase();
    final dayStartMs = CalendarDate.startOfDay(now).millisecondsSinceEpoch;
    final dayEndMs = CalendarDate.addDays(now, 1).millisecondsSinceEpoch;

    return db.transaction((txn) async {
      final liveMedRows =
          await txn.query('medicines', where: 'id = ?', whereArgs: [med.id], limit: 1);
      if (liveMedRows.isEmpty) {
        throw StateError('Cannot toggle dose for missing medicine: ${med.id}');
      }
      final liveMed = Medicine.fromMap(liveMedRows.first);

      final existingRows = await txn.query(
        'dose_logs',
        where: 'medicineId = ? AND timestampMs >= ? AND timestampMs < ?',
        whereArgs: [med.id, dayStartMs, dayEndMs],
        orderBy: 'timestampMs ASC',
      );
      final existingLogs = existingRows.map(DoseLog.fromMap).toList();

      if (slotIndex != null && slotIndex >= 0) {
        if (slotIndex < existingLogs.length) {
          return _applyExistingTransition(
            txn: txn,
            existing: existingLogs[slotIndex],
            liveMed: liveMed,
            normalizedAction: normalizedAction,
            snoozeMinutes: snoozeMinutes,
            now: now,
            skipReason: skipReason,
          );
        }
        return _insertFreshDoseLog(
          txn: txn,
          liveMed: liveMed,
          normalizedAction: normalizedAction,
          snoozeMinutes: snoozeMinutes,
          newLogId: newLogId,
          now: now,
          skipReason: skipReason,
        );
      }

      final expectedDoses = liveMed.expectedDailyDoses;
      if (expectedDoses >= 2) {
        final takenCount =
            existingLogs.where((l) => l.action.toLowerCase() == 'taken').length;

        if (existingLogs.isEmpty) {
          return _insertFreshDoseLog(
            txn: txn,
            liveMed: liveMed,
            normalizedAction: normalizedAction,
            snoozeMinutes: snoozeMinutes,
            newLogId: newLogId,
            now: now,
            skipReason: skipReason,
          );
        }

        final lastLog = existingLogs.last;
        final lastAction = lastLog.action.toLowerCase();
        if (normalizedAction == 'taken') {
          if (lastAction == 'taken' && takenCount < expectedDoses) {
            return _insertFreshDoseLog(
              txn: txn,
              liveMed: liveMed,
              normalizedAction: normalizedAction,
              snoozeMinutes: snoozeMinutes,
              newLogId: newLogId,
              now: now,
              skipReason: skipReason,
            );
          }
        } else if (lastAction == 'taken' && existingLogs.length < expectedDoses) {
          return _insertFreshDoseLog(
            txn: txn,
            liveMed: liveMed,
            normalizedAction: normalizedAction,
            snoozeMinutes: snoozeMinutes,
            newLogId: newLogId,
            now: now,
            skipReason: skipReason,
          );
        }

        return _applyExistingTransition(
          txn: txn,
          existing: lastLog,
          liveMed: liveMed,
          normalizedAction: normalizedAction,
          snoozeMinutes: snoozeMinutes,
          now: now,
          skipReason: skipReason,
        );
      }

      if (existingLogs.isNotEmpty) {
        return _applyExistingTransition(
          txn: txn,
          existing: existingLogs.last,
          liveMed: liveMed,
          normalizedAction: normalizedAction,
          snoozeMinutes: snoozeMinutes,
          now: now,
          skipReason: skipReason,
        );
      }

      return _insertFreshDoseLog(
        txn: txn,
        liveMed: liveMed,
        normalizedAction: normalizedAction,
        snoozeMinutes: snoozeMinutes,
        newLogId: newLogId,
        now: now,
        skipReason: skipReason,
      );
    });
  }

  Future<({String effect, DoseLog? activeLog, Medicine? updatedMed, bool triggeredLowStock})>
      _applyExistingTransition({
    required Transaction txn,
    required DoseLog existing,
    required Medicine liveMed,
    required String normalizedAction,
    required int snoozeMinutes,
    required DateTime now,
    String? skipReason,
  }) async {
    final normalizedSkipReason =
        skipReason != null && skipReason.trim().isNotEmpty
            ? skipReason.trim().toLowerCase()
            : null;
    final existingAction = existing.action.toLowerCase();
    if (existingAction == normalizedAction) {
      if (normalizedAction == 'snooze') {
        final updatedLog = DoseLog(
          id: existing.id,
          medicineId: liveMed.id,
          medicineName: liveMed.name,
          dosage: liveMed.dosage,
          unit: liveMed.unit,
          action: 'snooze',
          timestamp: now,
          notes: 'snoozed ${snoozeMinutes}m',
        );
        await txn.update(
          'dose_logs',
          updatedLog.toMap(),
          where: 'id = ?',
          whereArgs: [existing.id],
        );
        return (
          effect: 'snooze',
          activeLog: updatedLog,
          updatedMed: liveMed,
          triggeredLowStock: false,
        );
      }

      final deleted =
          await txn.delete('dose_logs', where: 'id = ?', whereArgs: [existing.id]);
      var nextMed = liveMed;
      if (deleted > 0 &&
          existingAction == 'taken' &&
          existing.notes != 'depleted_stock') {
        nextMed = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
        await txn.update(
          'medicines',
          nextMed.toMap(),
          where: 'id = ?',
          whereArgs: [nextMed.id],
        );
      }
      return (
        effect: 'untoggled',
        activeLog: null,
        updatedMed: nextMed,
        triggeredLowStock: false,
      );
    }

    final wasTaken = existingAction == 'taken';
    final willBeTaken = normalizedAction == 'taken';
    final wasDepleted = existing.notes == 'depleted_stock';
    final willBeDepleted = willBeTaken && liveMed.currentStock <= 0;

    final updatedLog = DoseLog(
      id: existing.id,
      medicineId: liveMed.id,
      medicineName: liveMed.name,
      dosage: liveMed.dosage,
      unit: liveMed.unit,
      action: normalizedAction,
      timestamp: now,
      notes: normalizedAction == 'snooze'
          ? 'snoozed ${snoozeMinutes}m'
          : (normalizedAction == 'skip'
              ? normalizedSkipReason
              : (willBeDepleted ? 'depleted_stock' : null)),
    );
    await txn.update(
      'dose_logs',
      updatedLog.toMap(),
      where: 'id = ?',
      whereArgs: [existing.id],
    );

    var nextMed = liveMed;
    var triggeredLowStock = false;
    if (wasTaken && !willBeTaken && !wasDepleted) {
      nextMed = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
      await txn.update(
        'medicines',
        nextMed.toMap(),
        where: 'id = ?',
        whereArgs: [nextMed.id],
      );
    } else if (!wasTaken && willBeTaken && liveMed.currentStock > 0) {
      nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
      await txn.update(
        'medicines',
        nextMed.toMap(),
        where: 'id = ?',
        whereArgs: [nextMed.id],
      );
      triggeredLowStock = !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
    }

    return (
      effect: normalizedAction,
      activeLog: updatedLog,
      updatedMed: nextMed,
      triggeredLowStock: triggeredLowStock,
    );
  }

  Future<({String effect, DoseLog? activeLog, Medicine? updatedMed, bool triggeredLowStock})>
      _insertFreshDoseLog({
    required Transaction txn,
    required Medicine liveMed,
    required String normalizedAction,
    required int snoozeMinutes,
    required String newLogId,
    required DateTime now,
    String? skipReason,
  }) async {
    final normalizedSkipReason =
        skipReason != null && skipReason.trim().isNotEmpty
            ? skipReason.trim().toLowerCase()
            : null;
    final willBeDepleted = normalizedAction == 'taken' && liveMed.currentStock <= 0;
    final newLog = DoseLog(
      id: newLogId,
      medicineId: liveMed.id,
      medicineName: liveMed.name,
      dosage: liveMed.dosage,
      unit: liveMed.unit,
      action: normalizedAction,
      timestamp: now,
      notes: normalizedAction == 'snooze'
          ? 'snoozed ${snoozeMinutes}m'
          : (normalizedAction == 'skip'
              ? normalizedSkipReason
              : (willBeDepleted ? 'depleted_stock' : null)),
    );
    await txn.insert('dose_logs', newLog.toMap());

    var nextMed = liveMed;
    var triggeredLowStock = false;
    if (normalizedAction == 'taken' && liveMed.currentStock > 0) {
      nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
      await txn.update(
        'medicines',
        nextMed.toMap(),
        where: 'id = ?',
        whereArgs: [nextMed.id],
      );
      triggeredLowStock = !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
    }
    return (
      effect: normalizedAction,
      activeLog: newLog,
      updatedMed: nextMed,
      triggeredLowStock: triggeredLowStock,
    );
  }

  /// Atomically logs a dose and derives stock depletion strictly from live DB state inside one transaction.
  Future<({Medicine? updatedMed, bool triggeredLowStock})>
      insertDoseWithStockTransaction(DoseLog log) async {
    final db = await _connectionManager.database;
    return db.transaction((txn) async {
      final liveMedRows = await txn.query(
        'medicines',
        where: 'id = ?',
        whereArgs: [log.medicineId],
        limit: 1,
      );
      if (liveMedRows.isEmpty) {
        throw StateError('Cannot record dose for missing medicine: ${log.medicineId}');
      }
      final liveMed = Medicine.fromMap(liveMedRows.first);

      final isTaken = log.action.toLowerCase() == 'taken';
      final willBeDepleted = isTaken && liveMed.currentStock <= 0;
      final sanitizedNotes = willBeDepleted
          ? 'depleted_stock'
          : (log.notes == 'depleted_stock' ? null : log.notes);
      final logToInsert = DoseLog(
        id: log.id,
        medicineId: liveMed.id,
        medicineName: liveMed.name,
        dosage: liveMed.dosage,
        unit: liveMed.unit,
        action: log.action,
        timestamp: log.timestamp,
        notes: sanitizedNotes,
      );
      await txn.insert('dose_logs', logToInsert.toMap());

      if (isTaken && liveMed.currentStock > 0) {
        final nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
        await txn.update(
          'medicines',
          nextMed.toMap(),
          where: 'id = ?',
          whereArgs: [nextMed.id],
        );
        final triggeredLow =
            !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
        return (updatedMed: nextMed, triggeredLowStock: triggeredLow);
      }
      return (updatedMed: liveMed, triggeredLowStock: false);
    });
  }

  /// Atomically deletes [logId] and restores stock only if a row was actually removed inside this txn.
  Future<({String? medicineId, String? action, Medicine? updatedMed, bool wasDeleted})>
      deleteDoseLogAndRestoreStockTransaction(String logId) async {
    final db = await _connectionManager.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'dose_logs',
        where: 'id = ?',
        whereArgs: [logId],
        limit: 1,
      );
      if (rows.isEmpty) {
        return (
          medicineId: null,
          action: null,
          updatedMed: null,
          wasDeleted: false,
        );
      }

      final existing = DoseLog.fromMap(rows.first);
      final deleted =
          await txn.delete('dose_logs', where: 'id = ?', whereArgs: [logId]);
      if (deleted == 0) {
        return (
          medicineId: null,
          action: null,
          updatedMed: null,
          wasDeleted: false,
        );
      }

      Medicine? updatedMed;
      if (existing.action.toLowerCase() == 'taken' &&
          existing.notes != 'depleted_stock') {
        final liveMedRows = await txn.query(
          'medicines',
          where: 'id = ?',
          whereArgs: [existing.medicineId],
          limit: 1,
        );
        if (liveMedRows.isNotEmpty) {
          final liveMed = Medicine.fromMap(liveMedRows.first);
          updatedMed = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
          await txn.update(
            'medicines',
            updatedMed.toMap(),
            where: 'id = ?',
            whereArgs: [updatedMed.id],
          );
        }
      }
      return (
        medicineId: existing.medicineId,
        action: existing.action,
        updatedMed: updatedMed,
        wasDeleted: true,
      );
    });
  }

  /// Atomically adds stock to a medicine using its live DB stock value and remembers [addedPills] as its pack size.
  Future<Medicine?> refillMedicineStockTransaction(
    String medId,
    int addedPills,
  ) async {
    if (addedPills <= 0) return null;
    final db = await _connectionManager.database;
    return db.transaction((txn) async {
      final rows = await txn.query(
        'medicines',
        where: 'id = ?',
        whereArgs: [medId],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      final liveMed = Medicine.fromMap(rows.first);
      final nextStock = liveMed.currentStock + addedPills;
      final updated = liveMed.copyWith(
        currentStock: nextStock,
        totalQuantity:
            liveMed.totalQuantity < nextStock ? nextStock : liveMed.totalQuantity,
        lastRefillSize: addedPills,
      );
      await txn.update(
        'medicines',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );
      return updated;
    });
  }

  /// Updates the optional note (such as a skip reason) on an existing dose log row.
  Future<DoseLog?> updateDoseLogNote(String logId, String? note) async {
    final db = await _connectionManager.database;
    final normalized = note != null && note.trim().isNotEmpty
        ? note.trim().toLowerCase()
        : null;
    final rows = await db.query(
      'dose_logs',
      where: 'id = ?',
      whereArgs: [logId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    await db.update(
      'dose_logs',
      {'notes': normalized},
      where: 'id = ?',
      whereArgs: [logId],
    );
    return DoseLog.fromMap({...rows.first, 'notes': normalized});
  }

  /// Counts snooze entries recorded for [medicineId] across the trailing [days] calendar window.
  Future<int> getRecentSnoozeCount(
    String medicineId, {
    int days = 7,
    DateTime? referenceTime,
  }) async {
    final db = await _connectionManager.database;
    final now = referenceTime ?? DateTime.now();
    final safeDays = days < 1 ? 1 : days;
    final startMs = CalendarDate.addDays(now, -(safeDays - 1)).millisecondsSinceEpoch;
    final endMs = CalendarDate.addDays(now, 1).millisecondsSinceEpoch;
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt
      FROM dose_logs
      WHERE medicineId = ?
        AND LOWER(action) = 'snooze'
        AND timestampMs >= ?
        AND timestampMs < ?
      ''',
      [medicineId, startMs, endMs],
    );
    final raw = result.firstOrNull?['cnt'];
    return raw is int ? raw : (raw is num ? raw.toInt() : 0);
  }
}
