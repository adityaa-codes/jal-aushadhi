import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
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

    test('clearAllData cleanly purges existing records and reseeds default vault schema', () async {
      // 1. Insert distinct custom records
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

      // 2. Clear all data
      await LocalDbService.instance.clearAllData();

      // 3. Verify custom records purged and default seeds restored
      final medsAfter = await LocalDbService.instance.getMedicines();
      expect(medsAfter.any((m) => m.id == 'custom_m1'), isFalse);
      expect(medsAfter.length, equals(4)); // 4 default seed medicines

      final todayWater = await LocalDbService.instance.getWaterLogsForDate(DateTime.now());
      expect(todayWater.any((w) => w.id == 'custom_w1'), isFalse);
      expect(todayWater.length, equals(4)); // 4 default seed logs for today

      final settings = await LocalDbService.instance.getUserSettings();
      expect(settings.bodyWeightKg, equals(68.0));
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
      final stats = await LocalDbService.instance.getStorageStats();
      expect(stats['medsCount'], greaterThan(0));
      expect(stats['waterCount'], greaterThan(0));
      expect(stats['dosesCount'], greaterThan(0));
      expect(stats['totalRecords'], equals(stats['medsCount'] + stats['waterCount'] + stats['dosesCount']));
      expect(stats['estimatedKb'], greaterThan(0));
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
  });
}
