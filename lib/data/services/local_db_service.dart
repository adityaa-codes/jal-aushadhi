import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/medicine.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/water_log.dart';
import '../../domain/models/user_settings.dart';

class LocalDbService {
  LocalDbService._();
  static final LocalDbService instance = LocalDbService._();

  Database? _db;
  String? dbPathOverride;
  final _uuid = const Uuid();

  void resetForTest({String? customPath}) {
    _db = null;
    dbPathOverride = customPath;
  }

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    // initialize sqflite FFI for Linux / Desktop / Unit Tests
    if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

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
      version: 1,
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
            notes TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE water_logs (
            id TEXT PRIMARY KEY,
            amountMl INTEGER NOT NULL,
            timestamp TEXT NOT NULL,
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

        // seed initial default settings & data
        await _seedInitialData(db);
      },
      onOpen: (db) async {
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN themeMode TEXT DEFAULT 'dark'");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN biometricLockEnabled INTEGER DEFAULT 0");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN autoRescheduleOnBoot INTEGER DEFAULT 1");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN pauseBeforeMealMinutes INTEGER DEFAULT 30");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN customTargetWaterMl INTEGER");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE user_settings ADD COLUMN hasCompletedOnboarding INTEGER DEFAULT 0");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE medicines ADD COLUMN isCritical INTEGER DEFAULT 0");
        } catch (_) {}
        try {
          await db.execute("ALTER TABLE medicines ADD COLUMN instructions TEXT DEFAULT ''");
        } catch (_) {}
      },
    );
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

  // --- DOSE LOGS ---
  Future<List<DoseLog>> getDoseLogs({DateTime? date}) async {
    final db = await database;
    if (date != null) {
      final start = DateTime(date.year, date.month, date.day).toIso8601String();
      final nextDay = DateTime(date.year, date.month, date.day + 1).toIso8601String();
      final maps = await db.query(
        'dose_logs',
        where: 'timestamp >= ? AND timestamp < ?',
        whereArgs: [start, nextDay],
        orderBy: 'timestamp DESC',
      );
      return maps.map((m) => DoseLog.fromMap(m)).toList();
    }
    final maps = await db.query('dose_logs', orderBy: 'timestamp DESC');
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
    final start = DateTime(date.year, date.month, date.day).toIso8601String();
    final nextDay = DateTime(date.year, date.month, date.day + 1).toIso8601String();
    final maps = await db.query(
      'water_logs',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [start, nextDay],
      orderBy: 'timestamp DESC',
    );
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  Future<List<WaterLog>> getWaterLogsBetween(DateTime start, DateTime end) async {
    final db = await database;
    final maps = await db.query(
      'water_logs',
      where: 'timestamp >= ? AND timestamp < ?',
      whereArgs: [start.toIso8601String(), end.toIso8601String()],
      orderBy: 'timestamp ASC',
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
    final maps = await db.query('water_logs', orderBy: 'timestamp DESC');
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  // --- USER SETTINGS ---
  Future<UserSettings> getUserSettings() async {
    final db = await database;
    final maps = await db.query('user_settings', where: 'id = ?', whereArgs: [1]);
    if (maps.isNotEmpty) {
      return UserSettings.fromMap(maps.first);
    }
    return const UserSettings();
  }

  Future<void> saveUserSettings(UserSettings settings) async {
    final db = await database;
    final map = settings.toMap();
    map['id'] = 1;
    await db.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // --- VAULT INITIALIZATION & ONBOARDING ---
  Future<void> initializeCleanVault(UserSettings settings) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      final updated = settings.copyWith(hasCompletedOnboarding: true);
      final map = updated.toMap();
      map['id'] = 1;
      await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> seedDemoRegimen([UserSettings? settings]) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      if (settings != null) {
        final updated = settings.copyWith(hasCompletedOnboarding: true);
        final map = updated.toMap();
        map['id'] = 1;
        await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
      } else {
        await txn.rawUpdate('UPDATE user_settings SET hasCompletedOnboarding = 1 WHERE id = 1');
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
      final data = json.decode(jsonStr) as Map<String, dynamic>;
      final db = await database;
      await db.transaction((txn) async {
        if (data.containsKey('medicines')) {
          await txn.delete('medicines');
          for (final m in data['medicines'] as List) {
            await txn.insert('medicines', Map<String, dynamic>.from(m as Map));
          }
        }
        if (data.containsKey('dose_logs')) {
          await txn.delete('dose_logs');
          for (final dl in data['dose_logs'] as List) {
            await txn.insert('dose_logs', Map<String, dynamic>.from(dl as Map));
          }
        }
        if (data.containsKey('water_logs')) {
          await txn.delete('water_logs');
          for (final wl in data['water_logs'] as List) {
            await txn.insert('water_logs', Map<String, dynamic>.from(wl as Map));
          }
        }
        if (data.containsKey('user_settings')) {
          await txn.delete('user_settings');
          for (final us in data['user_settings'] as List) {
            await txn.insert('user_settings', Map<String, dynamic>.from(us as Map));
          }
        }
      });
      return true;
    } catch (e) {
      debugPrint('Restore error: $e');
      return false;
    }
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      await txn.delete('user_settings');
      await _seedInitialData(txn);
    });
  }

  Future<Map<String, dynamic>> getStorageStats() async {
    final db = await database;
    final medsCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM medicines')) ?? 0;
    final dosesCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM dose_logs')) ?? 0;
    final waterCount = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM water_logs')) ?? 0;
    final totalRecords = medsCount + dosesCount + waterCount;

    return {
      'totalRecords': totalRecords,
      'medsCount': medsCount,
      'dosesCount': dosesCount,
      'waterCount': waterCount,
      'estimatedKb': (totalRecords * 2.4).round() + 12,
    };
  }
}
