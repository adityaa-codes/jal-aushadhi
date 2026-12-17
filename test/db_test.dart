import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  group('LocalDbService SQLite Schema & Transaction Resilience', () {
    test('database creates all expected tables and columns with proper types', () async {
      final db = await LocalDbService.instance.database;
      expect(db.isOpen, isTrue);

      // Verify tables exist
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
      );
      final tableNames = tables.map((t) => t['name'] as String).toSet();
      expect(tableNames, containsAll({'medicines', 'dose_logs', 'water_logs', 'user_settings'}));

      // Verify critical columns exist on medicines
      final medColumns = await db.rawQuery("PRAGMA table_info(medicines)");
      final medColNames = medColumns.map((c) => c['name'] as String).toSet();
      expect(medColNames, containsAll({
        'id', 'name', 'dosage', 'unit', 'format', 'scheduledTime',
        'foodTiming', 'frequency', 'currentStock', 'refillThreshold',
        'totalQuantity', 'isActive', 'isCritical', 'createdAt'
      }));

      // Verify user_settings columns
      final settingsColumns = await db.rawQuery("PRAGMA table_info(user_settings)");
      final settingsColNames = settingsColumns.map((c) => c['name'] as String).toSet();
      expect(settingsColNames, containsAll({
        'bodyWeightKg', 'calorieTarget', 'themeMode', 'biometricLockEnabled', 'autoRescheduleOnBoot'
      }));
    });

    test('clearAllData cleanly purges all tables and resets onboarding to false', () async {
      // 1. Insert distinct custom records and customized settings
      final customMed = Medicine(
        id: 'custom_m1',
        name: 'atorvastatin',
        dosage: '20',
        unit: 'mg',
        scheduledTime: '22:00',
        createdAt: DateTime.now(),
      );
      await LocalDbService.instance.insertMedicine(customMed);

      final customWater = WaterLog(
        id: 'custom_w1',
        amountMl: 750,
        timestamp: DateTime.now(),
        mealContext: 'workout',
      );
      await LocalDbService.instance.insertWaterLog(customWater);

      await LocalDbService.instance.saveUserSettings(
        const UserSettings(
          bodyWeightKg: 82.0,
          hasCompletedOnboarding: true,
          biometricLockEnabled: true,
        ),
      );

      // 2. Clear all data
      await LocalDbService.instance.clearAllData();

      // 3. Verify all tables are empty and settings reset cleanly to onboarding
      final medsAfter = await LocalDbService.instance.getMedicines();
      expect(medsAfter, isEmpty);

      final doseLogsAfter = await LocalDbService.instance.getDoseLogs();
      expect(doseLogsAfter, isEmpty);

      final todayWater = await LocalDbService.instance.getWaterLogsForDate(DateTime.now());
      expect(todayWater, isEmpty);

      final settings = await LocalDbService.instance.getUserSettings();
      expect(settings.bodyWeightKg, equals(68.0));
      expect(settings.hasCompletedOnboarding, isFalse);
      expect(settings.biometricLockEnabled, isFalse);
    });

    test('transactions roll back completely when constraint or query fails', () async {
      final db = await LocalDbService.instance.database;
      final initialMeds = await LocalDbService.instance.getMedicines();
      final initialCount = initialMeds.length;

      // Attempt transaction that performs a valid insert, then fails on an invalid statement
      try {
        await db.transaction((txn) async {
          await txn.insert('medicines', {
            'id': 'temp_should_rollback',
            'name': 'rollback_med',
            'dosage': '10',
            'unit': 'mg',
            'format': 'pill',
            'scheduledTime': '10:00',
            'foodTiming': 'anytime',
            'frequency': 'daily',
            'currentStock': 10,
            'refillThreshold': 5,
            'totalQuantity': 30,
            'isActive': 1,
            'isCritical': 0,
            'createdAt': DateTime.now().toIso8601String(),
          });

          // Deliberate SQL error to trigger rollback: invalid table
          await txn.rawQuery('SELECT * FROM non_existent_table_for_failure');
        });
        fail('Transaction should have thrown DatabaseException');
      } catch (e) {
        expect(e, isA<DatabaseException>());
      }

      // Verify that 'temp_should_rollback' was rolled back and NOT committed
      final medsAfter = await LocalDbService.instance.getMedicines();
      expect(medsAfter.length, equals(initialCount));
      expect(medsAfter.any((m) => m.id == 'temp_should_rollback'), isFalse);
    });

    test('storage stats accurately counts records and estimates byte footprint', () async {
      await LocalDbService.instance.seedDemoRegimen();
      final stats = await LocalDbService.instance.getStorageStats();
      expect(stats['medsCount'], greaterThan(0));
      expect(stats['waterCount'], greaterThan(0));
      expect(stats['dosesCount'], greaterThan(0));
      expect(stats['totalRecords'], equals(stats['medsCount'] + stats['waterCount'] + stats['dosesCount']));
      expect(stats['dbBytes'], greaterThan(0));
      expect(stats['estimatedKb'], equals(((stats['dbBytes'] as int) / 1024).ceil()));
    });

    test('dose log and water log date boundary filtering works across midnight', () async {
      final now = DateTime.now();
      final todayDate = DateTime(now.year, now.month, now.day);
      final yesterday = todayDate.subtract(const Duration(days: 1));

      // Insert log right at 23:59:59 yesterday
      final yesterdayLate = DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59);
      await LocalDbService.instance.insertWaterLog(
        WaterLog(id: 'w_yesterday', amountMl: 250, timestamp: yesterdayLate),
      );

      // Insert log at 00:00:01 today
      final todayEarly = DateTime(todayDate.year, todayDate.month, todayDate.day, 0, 0, 1);
      await LocalDbService.instance.insertWaterLog(
        WaterLog(id: 'w_today', amountMl: 300, timestamp: todayEarly),
      );

      // Query for today
      final todayLogs = await LocalDbService.instance.getWaterLogsForDate(todayDate);
      expect(todayLogs.any((w) => w.id == 'w_today'), isTrue);
      expect(todayLogs.any((w) => w.id == 'w_yesterday'), isFalse);

      // Query for yesterday
      final yesterdayLogs = await LocalDbService.instance.getWaterLogsForDate(yesterday);
      expect(yesterdayLogs.any((w) => w.id == 'w_yesterday'), isTrue);
      expect(yesterdayLogs.any((w) => w.id == 'w_today'), isFalse);
    });

    test('concurrent database getter calls resolve to one shared open handle', () async {
      final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_conc_');
      final dbPath = p.join(tempDir.path, 'concurrent.db');
      final service = LocalDbService(dbPathOverride: dbPath);
      addTearDown(() async {
        final db = await service.database;
        if (db.isOpen) await db.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final handles = await Future.wait([
        service.database,
        service.database,
        service.database,
        service.database,
      ]);
      for (final handle in handles) {
        expect(identical(handle, handles.first), isTrue);
        expect(handle.isOpen, isTrue);
      }
    });

    test('upgrades legacy v1 schema cleanly to v2 with columns, indexes, and timestampMs backfill', () async {
      final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_v1_upgrade_');
      final dbPath = p.join(tempDir.path, 'legacy_v1.db');
      addTearDown(() async {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      // Seed a legacy v1 SQLite database missing new columns and timestampMs
      final v1Db = await openDatabase(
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
              pauseAfterMealMinutes INTEGER NOT NULL,
              soundEnabled INTEGER NOT NULL,
              hapticsEnabled INTEGER NOT NULL
            )
          ''');
        },
      );

      final sampleTime = DateTime(2026, 12, 17, 9, 15);
      await v1Db.insert('medicines', {
        'id': 'v1_med',
        'name': 'Metformin XR',
        'dosage': '500',
        'unit': 'mg',
        'format': 'pill',
        'scheduledTime': '09:00',
        'foodTiming': 'after food',
        'frequency': 'daily',
        'currentStock': 20,
        'refillThreshold': 5,
        'totalQuantity': 30,
        'isActive': 1,
        'createdAt': sampleTime.toIso8601String(),
      });
      await v1Db.insert('dose_logs', {
        'id': 'v1_dl',
        'medicineId': 'v1_med',
        'medicineName': 'Metformin XR',
        'dosage': '500',
        'unit': 'mg',
        'action': 'taken',
        'timestamp': sampleTime.toIso8601String(),
        'notes': 'Legacy Entry',
      });
      await v1Db.insert('water_logs', {
        'id': 'v1_wl',
        'amountMl': 350,
        'timestamp': sampleTime.toIso8601String(),
        'mealContext': 'After Breakfast',
      });
      await v1Db.insert('user_settings', {
        'id': 1,
        'bodyWeightKg': 72.0,
        'calorieTarget': 2200,
        'activityLevel': 'moderate',
        'wakeTime': '07:00',
        'sleepTime': '23:00',
        'breakfastTime': '08:00',
        'lunchTime': '13:00',
        'dinnerTime': '20:00',
        'pauseAfterMealMinutes': 45,
        'soundEnabled': 1,
        'hapticsEnabled': 1,
      });
      await v1Db.close();

      // Reopen via LocalDbService (v2)
      final service = LocalDbService(dbPathOverride: dbPath);
      final upgradedDb = await service.database;
      addTearDown(() async {
        if (upgradedDb.isOpen) await upgradedDb.close();
      });

      final versionRow = await upgradedDb.rawQuery('PRAGMA user_version');
      expect(versionRow.first['user_version'], equals(2));

      final settings = await service.getUserSettings();
      expect(settings.bodyWeightKg, equals(72.0));
      expect(settings.hasCompletedOnboarding, isFalse);

      final meds = await service.getMedicines();
      expect(meds.single.name, equals('Metformin XR'));

      final doseLogs = await service.getDoseLogs(date: sampleTime);
      expect(doseLogs.single.id, equals('v1_dl'));
      expect(doseLogs.single.notes, equals('Legacy Entry'));

      final waterLogs = await service.getWaterLogsForDate(sampleTime);
      expect(waterLogs.single.id, equals('v1_wl'));
      expect(waterLogs.single.mealContext, equals('After Breakfast'));

      final rawDose = (await upgradedDb.query('dose_logs')).single;
      expect(rawDose['timestampMs'], equals(sampleTime.millisecondsSinceEpoch));
      expect((rawDose['timestamp'] as String).endsWith('Z'), isTrue);
    });
  });
}
