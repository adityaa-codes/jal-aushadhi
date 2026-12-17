import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../../core/platform/runtime_platform.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/water_log.dart';
import '../../domain/models/user_settings.dart';

class LocalDbService {
  LocalDbService({this.dbPathOverride});
  static LocalDbService instance = LocalDbService();

  static bool _ffiInitialized = false;

  /// Initializes sqflite_common_ffi at most once on desktop platforms.
  static void ensureDesktopSqliteInitialized() {
    if (_ffiInitialized) return;
    if (!kIsWeb && RuntimePlatform.isDesktop) {
      sqfliteFfiInit();
      if (databaseFactory != databaseFactoryFfi) {
        databaseFactory = databaseFactoryFfi;
      }
      _ffiInitialized = true;
    }
  }

  Database? _db;
  Future<Database>? _dbInitFuture;
  String? dbPathOverride;
  UserSettings? _cachedSettings;
  final _uuid = const Uuid();

  UserSettings? get cachedSettings => _cachedSettings;

  Future<void> closeDatabase() async {
    final pendingInit = _dbInitFuture;
    _dbInitFuture = null;
    if (pendingInit != null) {
      try {
        final db = await pendingInit;
        if (db.isOpen) await db.close();
      } catch (e) {
        if (kDebugMode) {
          debugPrint('LocalDbService.closeDatabase init error: $e');
        }
      }
    }
    final db = _db;
    _db = null;
    _cachedSettings = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  void resetForTest({String? customPath}) {
    _db = null;
    _dbInitFuture = null;
    _cachedSettings = null;
    dbPathOverride = customPath;
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _dbInitFuture ??= _initDatabase().then((db) {
      _db = db;
      _dbInitFuture = null;
      return db;
    }).catchError((Object e) {
      _dbInitFuture = null;
      throw e;
    });
    return _dbInitFuture!;
  }

  static const int databaseVersion = 2;

  Future<Database> _initDatabase() async {
    ensureDesktopSqliteInitialized();

    String dbPath;
    if (dbPathOverride != null) {
      dbPath = dbPathOverride!;
    } else if (kIsWeb) {
      dbPath = 'jal_aushadhi.db';
    } else {
      final docDir = await getApplicationDocumentsDirectory();
      dbPath = p.join(docDir.path, 'jal_aushadhi.db');
    }

    return await openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE medicines (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            dosage TEXT NOT NULL,
            unit TEXT NOT NULL,
            format TEXT NOT NULL,
            scheduledTime TEXT NOT NULL,
            foodTiming TEXT NOT NULL,
            frequency TEXT NOT NULL,
            currentStock INTEGER NOT NULL,
            refillThreshold INTEGER NOT NULL,
            totalQuantity INTEGER NOT NULL,
            isActive INTEGER NOT NULL,
            isCritical INTEGER NOT NULL DEFAULT 0,
            instructions TEXT DEFAULT '',
            createdAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE dose_logs (
            id TEXT PRIMARY KEY,
            medicineId TEXT NOT NULL,
            medicineName TEXT NOT NULL,
            dosage TEXT NOT NULL,
            unit TEXT NOT NULL,
            action TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            timestampMs INTEGER NOT NULL DEFAULT 0,
            notes TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE water_logs (
            id TEXT PRIMARY KEY,
            amountMl INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
            timestampMs INTEGER NOT NULL DEFAULT 0,
            mealContext TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE user_settings (
            id INTEGER PRIMARY KEY DEFAULT 1,
            bodyWeightKg REAL NOT NULL,
            calorieTarget INTEGER NOT NULL,
            activityLevel TEXT NOT NULL,
            wakeTime TEXT NOT NULL,
            sleepTime TEXT NOT NULL,
            breakfastTime TEXT NOT NULL,
            lunchTime TEXT NOT NULL,
            dinnerTime TEXT NOT NULL,
            pauseBeforeMealMinutes INTEGER DEFAULT 30,
            pauseAfterMealMinutes INTEGER NOT NULL,
            customTargetWaterMl INTEGER,
            soundEnabled INTEGER NOT NULL,
            hapticsEnabled INTEGER NOT NULL,
            themeMode TEXT DEFAULT 'dark',
            biometricLockEnabled INTEGER DEFAULT 0,
            autoRescheduleOnBoot INTEGER DEFAULT 1,
            hasCompletedOnboarding INTEGER DEFAULT 0
          )
        ''');

        await db.execute('CREATE INDEX idx_dose_logs_ts ON dose_logs (timestampMs)');
        await db.execute('CREATE INDEX idx_water_logs_ts ON water_logs (timestampMs)');

        // seed initial default settings & data
        await _seedInitialData(db);
        _cachedSettings = const UserSettings(hasCompletedOnboarding: false);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _upgradeV1ToV2(db);
        }
      },
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((col) => col['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _upgradeV1ToV2(Database db) async {
    await _addColumnIfMissing(db, 'user_settings', 'themeMode', "TEXT DEFAULT 'dark'");
    await _addColumnIfMissing(db, 'user_settings', 'biometricLockEnabled', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'user_settings', 'autoRescheduleOnBoot', 'INTEGER DEFAULT 1');
    await _addColumnIfMissing(db, 'user_settings', 'pauseBeforeMealMinutes', 'INTEGER DEFAULT 30');
    await _addColumnIfMissing(db, 'user_settings', 'customTargetWaterMl', 'INTEGER');
    await _addColumnIfMissing(db, 'user_settings', 'hasCompletedOnboarding', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'medicines', 'isCritical', 'INTEGER DEFAULT 0');
    await _addColumnIfMissing(db, 'medicines', 'instructions', "TEXT DEFAULT ''");
    await _addColumnIfMissing(db, 'dose_logs', 'timestampMs', 'INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, 'water_logs', 'timestampMs', 'INTEGER NOT NULL DEFAULT 0');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_dose_logs_ts ON dose_logs (timestampMs)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_water_logs_ts ON water_logs (timestampMs)');

    await db.transaction((txn) async {
      final doseRows = await txn.query('dose_logs', columns: ['id', 'timestamp', 'timestampMs']);
      for (final row in doseRows) {
        final rawTs = row['timestamp'] as String?;
        final parsed = rawTs != null ? DateTime.tryParse(rawTs) : null;
        if (parsed != null) {
          await txn.update(
            'dose_logs',
            {
              'timestamp': parsed.toUtc().toIso8601String(),
              'timestampMs': parsed.millisecondsSinceEpoch,
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }

      final waterRows = await txn.query('water_logs', columns: ['id', 'timestamp', 'timestampMs']);
      for (final row in waterRows) {
        final rawTs = row['timestamp'] as String?;
        final parsed = rawTs != null ? DateTime.tryParse(rawTs) : null;
        if (parsed != null) {
          await txn.update(
            'water_logs',
            {
              'timestamp': parsed.toUtc().toIso8601String(),
              'timestampMs': parsed.millisecondsSinceEpoch,
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }

      final medRows = await txn.query('medicines', columns: ['id', 'createdAt']);
      for (final row in medRows) {
        final rawTs = row['createdAt'] as String?;
        final parsed = rawTs != null ? DateTime.tryParse(rawTs) : null;
        if (parsed != null) {
          await txn.update(
            'medicines',
            {'createdAt': parsed.toUtc().toIso8601String()},
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    });
  }

  Future<void> _seedInitialData(DatabaseExecutor db, {bool hasCompletedOnboarding = false}) async {
    final now = DateTime.now();

    // insert initial settings
    await db.insert('user_settings', {
      'id': 1,
      'bodyWeightKg': 68.0,
      'calorieTarget': 2100,
      'activityLevel': 'moderate',
      'wakeTime': '07:00',
      'sleepTime': '23:00',
      'breakfastTime': '08:00',
      'lunchTime': '13:00',
      'dinnerTime': '20:00',
      'pauseBeforeMealMinutes': 30,
      'pauseAfterMealMinutes': 45,
      'customTargetWaterMl': null,
      'soundEnabled': 1,
      'hapticsEnabled': 1,
      'themeMode': 'dark',
      'biometricLockEnabled': 0,
      'autoRescheduleOnBoot': 1,
      'hasCompletedOnboarding': hasCompletedOnboarding ? 1 : 0,
    });

    await _seedDemoData(db, now);
  }

  Future<void> _seedDemoData(DatabaseExecutor db, [DateTime? referenceTime]) async {
    final now = referenceTime ?? DateTime.now();
    // seed sample active medicines
    final medicines = [
      Medicine(
        id: _uuid.v4(),
        name: 'metformin',
        dosage: '500',
        unit: 'mg',
        format: 'pill',
        scheduledTime: '08:30',
        foodTiming: 'after breakfast',
        frequency: 'daily',
        currentStock: 14,
        refillThreshold: 7,
        totalQuantity: 30,
        isCritical: true,
        createdAt: now.subtract(const Duration(days: 16)),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'vitamin b-complex',
        dosage: '1',
        unit: 'capsule',
        format: 'capsule',
        scheduledTime: '08:00',
        foodTiming: 'before breakfast',
        frequency: 'weekdays',
        currentStock: 45,
        refillThreshold: 10,
        totalQuantity: 60,
        createdAt: now.subtract(const Duration(days: 15)),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'vitamin d3',
        dosage: '1000',
        unit: 'iu',
        format: 'drops',
        scheduledTime: '13:00',
        foodTiming: 'with lunch',
        frequency: 'mon, wed, fri',
        currentStock: 28,
        refillThreshold: 5,
        totalQuantity: 30,
        createdAt: now.subtract(const Duration(days: 10)),
      ),
      Medicine(
        id: _uuid.v4(),
        name: 'omega 3',
        dosage: '1000',
        unit: 'mg',
        format: 'capsule',
        scheduledTime: '20:30',
        foodTiming: 'after dinner',
        frequency: 'daily',
        currentStock: 7, // low stock alert!
        refillThreshold: 7,
        totalQuantity: 30,
        createdAt: now.subtract(const Duration(days: 23)),
      ),
    ];

    for (final med in medicines) {
      await db.insert('medicines', med.toMap());
    }

    // seed sample water logs for today
    final todayMorning = DateTime(now.year, now.month, now.day, 8, 0);
    final todayMid = DateTime(now.year, now.month, now.day, 10, 30);
    final todayLunch = DateTime(now.year, now.month, now.day, 12, 30);
    final todayAfternoon = DateTime(now.year, now.month, now.day, 14, 45);

    final waterLogs = [
      WaterLog(id: _uuid.v4(), amountMl: 300, timestamp: todayMorning, mealContext: 'before breakfast'),
      WaterLog(id: _uuid.v4(), amountMl: 250, timestamp: todayMid, mealContext: 'morning interval'),
      WaterLog(id: _uuid.v4(), amountMl: 400, timestamp: todayLunch, mealContext: 'before lunch'),
      WaterLog(id: _uuid.v4(), amountMl: 500, timestamp: todayAfternoon, mealContext: 'afternoon hydrate'),
    ];

    for (final wl in waterLogs) {
      await db.insert('water_logs', wl.toMap());
    }

    // seed past 6 days water logs for 7-day chart
    for (int i = 1; i <= 6; i++) {
      final pastDate = now.subtract(Duration(days: i));
      final randomAmount = 2100 + (i * 70 % 400);
      await db.insert('water_logs', WaterLog(
        id: _uuid.v4(),
        amountMl: randomAmount,
        timestamp: DateTime(pastDate.year, pastDate.month, pastDate.day, 14, 0),
        mealContext: 'daily aggregated',
      ).toMap());
    }

    // seed today's initial dose logs
    await db.insert('dose_logs', DoseLog(
      id: _uuid.v4(),
      medicineId: medicines[0].id,
      medicineName: medicines[0].name,
      dosage: medicines[0].dosage,
      unit: medicines[0].unit,
      action: 'taken',
      timestamp: DateTime(now.year, now.month, now.day, 8, 31),
    ).toMap());
  }

  // --- MEDICINE CRUD ---
  Future<List<Medicine>> getMedicines() async {
    final db = await database;
    final maps = await db.query('medicines', orderBy: 'scheduledTime ASC');
    return maps.map((m) => Medicine.fromMap(m)).toList();
  }

  Future<void> insertMedicine(Medicine medicine) async {
    final db = await database;
    await db.insert('medicines', medicine.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateMedicine(Medicine medicine) async {
    final db = await database;
    await db.update('medicines', medicine.toMap(), where: 'id = ?', whereArgs: [medicine.id]);
  }

  Future<void> deleteMedicine(String id) async {
    final db = await database;
    await db.delete('medicines', where: 'id = ?', whereArgs: [id]);
  }

  /// Atomically toggles a today's dose action and adjusts live DB stock inside one transaction.
  Future<({String effect, DoseLog? activeLog, Medicine? updatedMed, bool triggeredLowStock})>
      mutateDoseToggleTransaction({
    required Medicine med,
    required String targetAction,
    required int snoozeMinutes,
    required String newLogId,
    required DateTime now,
  }) async {
    final db = await database;
    final normalizedAction = targetAction.trim().toLowerCase();
    final dayStartMs = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final dayEndMs = DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch;

    return await db.transaction((txn) async {
      final liveMedRows = await txn.query('medicines', where: 'id = ?', whereArgs: [med.id], limit: 1);
      final hasLiveMed = liveMedRows.isNotEmpty;
      final liveMed = hasLiveMed ? Medicine.fromMap(liveMedRows.first) : med;

      final existingRows = await txn.query(
        'dose_logs',
        where: 'medicineId = ? AND timestampMs >= ? AND timestampMs < ?',
        whereArgs: [med.id, dayStartMs, dayEndMs],
        orderBy: 'timestampMs DESC',
        limit: 1,
      );
      final existing = existingRows.isNotEmpty ? DoseLog.fromMap(existingRows.first) : null;

      if (existing != null) {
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
            await txn.update('dose_logs', updatedLog.toMap(), where: 'id = ?', whereArgs: [existing.id]);
            return (effect: 'snooze', activeLog: updatedLog, updatedMed: liveMed, triggeredLowStock: false);
          }

          // Toggle off -> delete existing log and restore stock if taken
          await txn.delete('dose_logs', where: 'id = ?', whereArgs: [existing.id]);
          Medicine nextMed = liveMed;
          if (existingAction == 'taken' && existing.notes != 'depleted_stock' && hasLiveMed) {
            nextMed = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
            await txn.update('medicines', nextMed.toMap(), where: 'id = ?', whereArgs: [nextMed.id]);
          }
          return (effect: 'untoggled', activeLog: null, updatedMed: nextMed, triggeredLowStock: false);
        } else {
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
                : (willBeDepleted ? 'depleted_stock' : null),
          );
          await txn.update('dose_logs', updatedLog.toMap(), where: 'id = ?', whereArgs: [existing.id]);

          Medicine nextMed = liveMed;
          bool triggeredLowStock = false;
          if (wasTaken && !willBeTaken && !wasDepleted && hasLiveMed) {
            nextMed = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
            await txn.update('medicines', nextMed.toMap(), where: 'id = ?', whereArgs: [nextMed.id]);
          } else if (!wasTaken && willBeTaken && liveMed.currentStock > 0 && hasLiveMed) {
            nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
            await txn.update('medicines', nextMed.toMap(), where: 'id = ?', whereArgs: [nextMed.id]);
            triggeredLowStock = !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
          }
          return (
            effect: normalizedAction,
            activeLog: updatedLog,
            updatedMed: nextMed,
            triggeredLowStock: triggeredLowStock,
          );
        }
      }

      // No existing log today -> insert fresh log and decrement live stock if taken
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
            : (willBeDepleted ? 'depleted_stock' : null),
      );
      await txn.insert('dose_logs', newLog.toMap());

      Medicine nextMed = liveMed;
      bool triggeredLowStock = false;
      if (normalizedAction == 'taken' && liveMed.currentStock > 0 && hasLiveMed) {
        nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
        await txn.update('medicines', nextMed.toMap(), where: 'id = ?', whereArgs: [nextMed.id]);
        triggeredLowStock = !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
      }
      return (
        effect: normalizedAction,
        activeLog: newLog,
        updatedMed: nextMed,
        triggeredLowStock: triggeredLowStock,
      );
    });
  }

  /// Atomically logs a dose and adjusts live stock inside one SQLite transaction.
  Future<({Medicine? updatedMed, bool triggeredLowStock})> insertDoseWithStockTransaction(DoseLog log) async {
    final db = await database;
    return await db.transaction((txn) async {
      final liveMedRows = await txn.query('medicines', where: 'id = ?', whereArgs: [log.medicineId], limit: 1);
      final hasLiveMed = liveMedRows.isNotEmpty;
      final liveMed = hasLiveMed ? Medicine.fromMap(liveMedRows.first) : null;

      final isTaken = log.action.toLowerCase() == 'taken';
      final willBeDepleted = isTaken && (liveMed == null || liveMed.currentStock <= 0);
      final logToInsert = isTaken && willBeDepleted && log.notes == null
          ? DoseLog(
              id: log.id,
              medicineId: log.medicineId,
              medicineName: log.medicineName,
              dosage: log.dosage,
              unit: log.unit,
              action: log.action,
              timestamp: log.timestamp,
              notes: 'depleted_stock',
            )
          : log;
      await txn.insert('dose_logs', logToInsert.toMap());

      if (isTaken && liveMed != null && liveMed.currentStock > 0) {
        final nextMed = liveMed.copyWith(currentStock: liveMed.currentStock - 1);
        await txn.update('medicines', nextMed.toMap(), where: 'id = ?', whereArgs: [nextMed.id]);
        final triggeredLow = !liveMed.isLowStock && nextMed.isActive && nextMed.isLowStock;
        return (updatedMed: nextMed, triggeredLowStock: triggeredLow);
      }
      return (updatedMed: liveMed, triggeredLowStock: false);
    });
  }

  /// Atomically deletes a dose log and restores stock if the log consumed stock.
  Future<({String? medicineId, String? action})> deleteDoseLogAndRestoreStockTransaction(
    String logId, {
    String? fallbackMedicineId,
    String? fallbackAction,
    String? fallbackNotes,
  }) async {
    final db = await database;
    return await db.transaction((txn) async {
      final rows = await txn.query('dose_logs', where: 'id = ?', whereArgs: [logId], limit: 1);
      final existing = rows.isNotEmpty ? DoseLog.fromMap(rows.first) : null;
      final medId = existing?.medicineId ?? fallbackMedicineId;
      final action = existing?.action ?? fallbackAction;
      final notes = existing?.notes ?? fallbackNotes;

      await txn.delete('dose_logs', where: 'id = ?', whereArgs: [logId]);

      if (medId != null && action?.toLowerCase() == 'taken' && notes != 'depleted_stock') {
        final liveMedRows = await txn.query('medicines', where: 'id = ?', whereArgs: [medId], limit: 1);
        if (liveMedRows.isNotEmpty) {
          final liveMed = Medicine.fromMap(liveMedRows.first);
          final updated = liveMed.copyWith(currentStock: liveMed.currentStock + 1);
          await txn.update('medicines', updated.toMap(), where: 'id = ?', whereArgs: [updated.id]);
        }
      }
      return (medicineId: medId, action: action);
    });
  }

  /// Atomically adds stock to a medicine using its live DB stock value.
  Future<Medicine?> refillMedicineStockTransaction(String medId, int addedPills) async {
    if (addedPills <= 0) return null;
    final db = await database;
    return await db.transaction((txn) async {
      final rows = await txn.query('medicines', where: 'id = ?', whereArgs: [medId], limit: 1);
      if (rows.isEmpty) return null;
      final liveMed = Medicine.fromMap(rows.first);
      final nextStock = liveMed.currentStock + addedPills;
      final updated = liveMed.copyWith(
        currentStock: nextStock,
        totalQuantity: liveMed.totalQuantity < nextStock ? nextStock : liveMed.totalQuantity,
      );
      await txn.update('medicines', updated.toMap(), where: 'id = ?', whereArgs: [updated.id]);
      return updated;
    });
  }

  // --- DOSE LOGS ---
  Future<List<DoseLog>> getDoseLogs({DateTime? date}) async {
    final db = await database;
    if (date != null) {
      final startMs = DateTime(date.year, date.month, date.day).millisecondsSinceEpoch;
      final nextDayMs = DateTime(date.year, date.month, date.day + 1).millisecondsSinceEpoch;
      final maps = await db.query(
        'dose_logs',
        where: 'timestampMs >= ? AND timestampMs < ?',
        whereArgs: [startMs, nextDayMs],
        orderBy: 'timestampMs DESC',
      );
      return maps.map((m) => DoseLog.fromMap(m)).toList();
    }
    final maps = await db.query('dose_logs', orderBy: 'timestampMs DESC');
    return maps.map((m) => DoseLog.fromMap(m)).toList();
  }

  Future<void> insertDoseLog(DoseLog log) async {
    final db = await database;
    await db.insert('dose_logs', log.toMap());
  }

  Future<void> updateDoseLog(DoseLog log) async {
    final db = await database;
    await db.update('dose_logs', log.toMap(), where: 'id = ?', whereArgs: [log.id]);
  }

  Future<void> deleteDoseLog(String id) async {
    final db = await database;
    await db.delete('dose_logs', where: 'id = ?', whereArgs: [id]);
  }

  // --- WATER LOGS ---
  Future<List<WaterLog>> getWaterLogsForDate(DateTime date) async {
    final db = await database;
    final startMs = DateTime(date.year, date.month, date.day).millisecondsSinceEpoch;
    final nextDayMs = DateTime(date.year, date.month, date.day + 1).millisecondsSinceEpoch;
    final maps = await db.query(
      'water_logs',
      where: 'timestampMs >= ? AND timestampMs < ?',
      whereArgs: [startMs, nextDayMs],
      orderBy: 'timestampMs DESC',
    );
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  Future<List<WaterLog>> getWaterLogsBetween(DateTime start, DateTime end) async {
    final db = await database;
    final maps = await db.query(
      'water_logs',
      where: 'timestampMs >= ? AND timestampMs < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'timestampMs ASC',
    );
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  Future<void> insertWaterLog(WaterLog log) async {
    final db = await database;
    await db.insert('water_logs', log.toMap());
  }

  Future<void> deleteWaterLog(String id) async {
    final db = await database;
    await db.delete('water_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<WaterLog>> getAllWaterLogs() async {
    final db = await database;
    final maps = await db.query('water_logs', orderBy: 'timestampMs DESC');
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  // --- USER SETTINGS ---
  Future<UserSettings> getUserSettings() async {
    final db = await database;
    final maps = await db.query('user_settings', where: 'id = ?', whereArgs: [1]);
    if (maps.isNotEmpty) {
      final settings = UserSettings.fromMap(maps.first);
      _cachedSettings = settings;
      return settings;
    }
    const defaults = UserSettings();
    _cachedSettings = defaults;
    return defaults;
  }

  Future<void> saveUserSettings(UserSettings settings) async {
    final db = await database;
    final normalized = settings.copyWith(id: 1);
    final map = normalized.toMap();
    map['id'] = 1;
    await db.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
    _cachedSettings = normalized;
  }

  // --- VAULT INITIALIZATION & ONBOARDING ---
  Future<void> initializeCleanVault(UserSettings settings) async {
    final db = await database;
    final updated = settings.copyWith(id: 1, hasCompletedOnboarding: true);
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      final map = updated.toMap();
      map['id'] = 1;
      await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    _cachedSettings = updated;
  }

  Future<void> seedDemoRegimen([UserSettings? settings]) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      if (settings != null) {
        final updated = settings.copyWith(id: 1, hasCompletedOnboarding: true);
        final map = updated.toMap();
        map['id'] = 1;
        await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
        _cachedSettings = updated;
      } else {
        await txn.rawUpdate('UPDATE user_settings SET hasCompletedOnboarding = 1 WHERE id = 1');
        if (_cachedSettings != null) {
          _cachedSettings = _cachedSettings!.copyWith(hasCompletedOnboarding: true);
        }
      }
      await _seedDemoData(txn, DateTime.now());
    });
  }

  // --- LOCAL EXPORT / IMPORT / CLEAR ---
  Future<String> exportJsonBackup() async {
    final db = await database;
    final meds = await db.query('medicines');
    final doseLogs = await db.query('dose_logs');
    final waterLogs = await db.query('water_logs');
    final settings = await db.query('user_settings');

    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'jal_aushadhi',
      'version': '1.0.0',
      'medicines': meds,
      'dose_logs': doseLogs,
      'water_logs': waterLogs,
      'user_settings': settings,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<bool> restoreJsonBackup(String jsonStr) async {
    try {
      final decoded = json.decode(jsonStr);
      if (decoded is! Map<String, dynamic>) {
        return false;
      }

      const allowedKeys = {'medicines', 'dose_logs', 'water_logs', 'user_settings'};
      final hasTable = decoded.keys.any(allowedKeys.contains);
      if (!hasTable) {
        return false;
      }

      // Validate and normalize every record before starting the database transaction.
      final medicines = decoded.containsKey('medicines')
          ? (decoded['medicines'] as List)
              .map((m) => Medicine.fromMap(Map<String, dynamic>.from(m as Map)))
              .toList()
          : null;
      final doseLogs = decoded.containsKey('dose_logs')
          ? (decoded['dose_logs'] as List)
              .map((dl) => DoseLog.fromMap(Map<String, dynamic>.from(dl as Map)))
              .toList()
          : null;
      final waterLogs = decoded.containsKey('water_logs')
          ? (decoded['water_logs'] as List)
              .map((wl) => WaterLog.fromMap(Map<String, dynamic>.from(wl as Map)))
              .toList()
          : null;
      final settingsList = decoded.containsKey('user_settings')
          ? (decoded['user_settings'] as List)
              .map((us) => UserSettings.fromMap(Map<String, dynamic>.from(us as Map)).copyWith(id: 1))
              .toList()
          : null;

      final db = await database;
      UserSettings? restoredSettings;
      await db.transaction((txn) async {
        if (medicines != null) {
          await txn.delete('medicines');
          for (final m in medicines) {
            await txn.insert('medicines', m.toMap());
          }
        }
        if (doseLogs != null) {
          await txn.delete('dose_logs');
          for (final dl in doseLogs) {
            await txn.insert('dose_logs', dl.toMap());
          }
        }
        if (waterLogs != null) {
          await txn.delete('water_logs');
          for (final wl in waterLogs) {
            await txn.insert('water_logs', wl.toMap());
          }
        }
        if (settingsList != null) {
          if (settingsList.isNotEmpty) {
            await txn.delete('user_settings');
            final primarySettings = settingsList.first.copyWith(id: 1);
            final map = primarySettings.toMap();
            map['id'] = 1;
            await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
            restoredSettings = primarySettings;
          } else {
            // Do not leave user_settings empty when backup includes an empty array.
            final existing = await txn.query('user_settings', where: 'id = ?', whereArgs: [1]);
            if (existing.isEmpty) {
              const fallback = UserSettings(hasCompletedOnboarding: true);
              await txn.insert('user_settings', fallback.toMap()..['id'] = 1);
              restoredSettings = fallback;
            }
          }
        }
      });
      if (restoredSettings != null) {
        _cachedSettings = restoredSettings;
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Restore error: $e');
      }
      return false;
    }
  }

  Future<void> clearAllData() async {
    final db = await database;
    const cleanDefaults = UserSettings(hasCompletedOnboarding: false);
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      await txn.delete('user_settings');
      final map = cleanDefaults.toMap();
      map['id'] = 1;
      await txn.insert('user_settings', map);
    });
    _cachedSettings = cleanDefaults;
  }

  Future<Map<String, dynamic>> getStorageStats() async {
    final db = await database;
    final medsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM medicines')) ?? 0;
    final dosesCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM dose_logs')) ?? 0;
    final waterCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM water_logs')) ?? 0;
    final totalRecords = medsCount + dosesCount + waterCount;

    final pageCount = Sqflite.firstIntValue(await db.rawQuery('PRAGMA page_count')) ?? 0;
    final pageSize = Sqflite.firstIntValue(await db.rawQuery('PRAGMA page_size')) ?? 0;
    final dbBytes = pageCount * pageSize;
    final estimatedKb = dbBytes > 0 ? (dbBytes / 1024).ceil() : 0;

    return {
      'totalRecords': totalRecords,
      'medsCount': medsCount,
      'dosesCount': dosesCount,
      'waterCount': waterCount,
      'dbBytes': dbBytes,
      'estimatedKb': estimatedKb,
    };
  }
}
