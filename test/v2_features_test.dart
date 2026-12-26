import 'dart:io';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/dose_log.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/utils/meal_anchor.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('v2 first-principles domain & SQLite v5', () {
    test('migrates v4 database to v5 and backfills lastRefillSize from totalQuantity', () async {
      final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_v4_to_v5_');
      final dbPath = p.join(tempDir.path, 'legacy_v4.db');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final v4Db = await openDatabase(
        dbPath,
        version: 4,
        onCreate: (db, _) async {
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
              createdAt TEXT NOT NULL,
              updatedAtMs INTEGER NOT NULL DEFAULT 0,
              deletedAtMs INTEGER,
              serverRev INTEGER NOT NULL DEFAULT 0,
              lastModifiedByUserId TEXT,
              isSeedDemo INTEGER NOT NULL DEFAULT 0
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
              notes TEXT,
              scheduledSlotMs INTEGER,
              updatedAtMs INTEGER NOT NULL DEFAULT 0,
              deletedAtMs INTEGER,
              serverRev INTEGER NOT NULL DEFAULT 0,
              loggedByUserId TEXT,
              stockDelta INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE water_logs (
              id TEXT PRIMARY KEY,
              amountMl INTEGER NOT NULL,
              timestamp TEXT NOT NULL,
              timestampMs INTEGER NOT NULL DEFAULT 0,
              mealContext TEXT NOT NULL,
              updatedAtMs INTEGER NOT NULL DEFAULT 0,
              deletedAtMs INTEGER,
              serverRev INTEGER NOT NULL DEFAULT 0,
              loggedByUserId TEXT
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
        },
      );

      await v4Db.insert('medicines', {
        'id': 'med_strip_15',
        'name': 'metformin',
        'dosage': '500',
        'unit': 'mg',
        'format': 'pill',
        'scheduledTime': '08:30',
        'foodTiming': 'after food',
        'frequency': 'daily',
        'currentStock': 4,
        'refillThreshold': 5,
        'totalQuantity': 15,
        'isActive': 1,
        'isCritical': 0,
        'instructions': '',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });
      await v4Db.insert('user_settings', {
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
        'hasCompletedOnboarding': 1,
      });
      await v4Db.close();

      final service = LocalDbService(dbPathOverride: dbPath);
      addTearDown(service.closeDatabase);

      final meds = await service.getMedicines();
      expect(meds.single.lastRefillSize, equals(15));
      expect(meds.single.mealAnchor, isNull);

      final settings = await service.getUserSettings();
      expect(settings.waterContainerSmallMl, equals(150));
      expect(settings.waterContainerMediumMl, equals(250));
      expect(settings.waterContainerLargeMl, equals(500));
      expect(settings.primaryWaterContainer, equals('medium'));
      expect(settings.partnerGraceMinutes, equals(30));
    });

    test('UpdateSettingsUseCase keeps meal-anchored medicines synced to updated meal times', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('medicines');

      final anchored = Medicine(
        id: 'med-anchored',
        name: 'vitamin d3',
        dosage: '1000',
        unit: 'iu',
        format: 'capsule',
        scheduledTime: '08:30',
        mealAnchor: MealAnchor.afterBreakfast.id,
        createdAt: DateTime.now(),
      );
      final fixed = Medicine(
        id: 'med-fixed',
        name: 'melatonin',
        dosage: '3',
        unit: 'mg',
        scheduledTime: '22:00',
        createdAt: DateTime.now(),
      );
      await deps.medicineRepo.addMedicine(anchored);
      await deps.medicineRepo.addMedicine(fixed);

      const nextSettings = UserSettings(breakfastTime: '09:15');
      await deps.updateSettingsUseCase.execute(nextSettings);

      final updatedMeds = await deps.medicineRepo.getMedicines();
      final updatedAnchored = updatedMeds.firstWhere((m) => m.id == 'med-anchored');
      final updatedFixed = updatedMeds.firstWhere((m) => m.id == 'med-fixed');

      expect(updatedAnchored.scheduledTime, equals('09:45'));
      expect(updatedFixed.scheduledTime, equals('22:00'));
    });

    test('refill remembers lastRefillSize and action_refill notification refills by that size', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('medicines');

      final med = Medicine(
        id: 'med-refill-mem',
        name: 'atorvastatin',
        dosage: '10',
        scheduledTime: '21:00',
        currentStock: 2,
        totalQuantity: 10,
        lastRefillSize: 10,
        createdAt: DateTime.now(),
      );
      await deps.medicineRepo.addMedicine(med);

      // Refilling +15 updates lastRefillSize to 15.
      final afterFirst = await deps.medicineRepo.refillStock(med, 15);
      expect(afterFirst!.currentStock, equals(17));
      expect(afterFirst.lastRefillSize, equals(15));

      // Trigger action_refill notification response — adds remembered 15 again.
      await deps.notificationService.processNotificationResponse(
        const NotificationResponse(
          notificationResponseType: NotificationResponseType.selectedNotificationAction,
          id: 7001,
          actionId: 'action_refill',
          payload: 'med-refill-mem',
        ),
      );
      final afterNotif = (await deps.medicineRepo.getMedicines()).single;
      expect(afterNotif.currentStock, equals(32));
    });

    test('batch takeAllInWindow returns inserted IDs, skipReason persists, and snooze counter works', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('dose_logs');
      await db.delete('medicines');

      final m1 = Medicine(id: 'm1', name: 'med a', dosage: '10', scheduledTime: '08:00', currentStock: 10, createdAt: DateTime.now());
      final m2 = Medicine(id: 'm2', name: 'med b', dosage: '20', scheduledTime: '08:30', currentStock: 10, createdAt: DateTime.now());
      await deps.medicineRepo.addMedicine(m1);
      await deps.medicineRepo.addMedicine(m2);

      // Batch take all
      final ids = await deps.logDoseUseCase.takeAllInWindow([m1, m2]);
      expect(ids.length, equals(2));
      for (final id in ids) {
        await deps.undoDoseUseCase.execute(id);
      }
      expect(await deps.medicineRepo.getTodayDoseLogs(), isEmpty);

      // Skip reason + update note
      final skipLog = await deps.logDoseUseCase.toggleDose(m1, 'skip', skipReason: 'ran out');
      expect(skipLog!.notes, equals('ran out'));
      final updated = await deps.logDoseUseCase.updateDoseNote(skipLog.id, 'doctor advised');
      expect(updated!.notes, equals('doctor advised'));

      // Trailing 7-day snooze count
      final now = DateTime.now();
      for (int i = 0; i < 3; i++) {
        await deps.dbService.insertDoseWithStockTransaction(
          DoseLog(
            id: 'snz-$i',
            medicineId: 'm2',
            medicineName: 'med b',
            dosage: '20',
            unit: 'mg',
            action: 'snooze',
            timestamp: now.subtract(Duration(days: i)),
          ),
        );
      }
      expect(await deps.logDoseUseCase.getRecentSnoozeCount('m2', days: 7), equals(3));
    });

    test('formatReadableDiffLines produces calm lowercase key/value lines without JSON braces', () {
      final lines = formatReadableDiffLines({
        'name': 'Metformin',
        'dosage': '500',
        'unit': 'MG',
        'scheduledTime': '09:00',
        'isCritical': true,
        'customTargetWaterMl': 2400,
      });
      expect(lines, contains('name: metformin'));
      expect(lines, contains('dose: 500'));
      expect(lines, contains('unit: mg'));
      expect(lines, contains('time: 09:00'));
      expect(lines, contains('urgent: yes'));
      expect(lines, contains('water goal: 2400 ml'));
      expect(lines.every((l) => !l.contains('{') && !l.contains('"')), isTrue);
    });
  });
}
