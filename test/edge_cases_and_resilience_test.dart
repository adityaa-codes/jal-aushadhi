import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/dose_log.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/clinical_report_service.dart';
import 'package:jal_aushadhi/data/services/hydration_schedule_service.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/data/services/vibration_service.dart';
import 'package:jal_aushadhi/data/services/widget_sync_service.dart';
import 'package:jal_aushadhi/data/repositories/medicine_repository.dart';
import 'package:jal_aushadhi/data/repositories/water_repository.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('BackupService Vault Integrity & Tamper Defenses', () {
    test('rejects empty and whitespace-only backup strings', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final emptyResult = await backup.restoreVault('');
      expect(emptyResult.success, isFalse);
      expect(emptyResult.message, contains('empty backup payload'));

      final spaceResult = await backup.restoreVault('   \n\t  ');
      expect(spaceResult.success, isFalse);
      expect(spaceResult.message, contains('empty backup payload'));
    });

    test('rejects malformed JSON syntax gracefully', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final malformed = await backup.restoreVault('{ "incomplete": true');
      expect(malformed.success, isFalse);
      expect(malformed.message, contains('json syntax error'));
    });

    test('rejects non-object JSON payloads (lists, primitives)', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final listPayload = await backup.restoreVault('[1, 2, 3, "fake"]');
      expect(listPayload.success, isFalse);

      final primitivePayload = await backup.restoreVault('"just a string"');
      expect(primitivePayload.success, isFalse);

      final emptyObjPayload = await backup.restoreVault('{}');
      expect(emptyObjPayload.success, isFalse);

      final unsignedLegacyPayload = await backup.restoreVault(
        json.encode({
          'medicines': <dynamic>[],
          'water_logs': <dynamic>[],
          'dose_logs': <dynamic>[],
        }),
      );
      expect(unsignedLegacyPayload.success, isFalse);
      expect(unsignedLegacyPayload.message, contains('missing backup envelope schema'));
    });

    test('rejects unsupported future schema versions', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final futureEnvelope = json.encode({
        'schema': 'jal_aushadhi_integrity_v99',
        'exportedAt': DateTime.now().toIso8601String(),
        'checksum': 'abc123dummy',
        'payload': '{"data": true}',
      });

      final result = await backup.restoreVault(futureEnvelope);
      expect(result.success, isFalse);
      expect(result.message, contains('unsupported schema version: jal_aushadhi_integrity_v99'));
    });

    test('rejects envelopes with empty or missing checksum/payload keys', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final missingChecksum = json.encode({
        'schema': 'jal_aushadhi_integrity_v1',
        'payload': '{"test": 1}',
      });
      final res1 = await backup.restoreVault(missingChecksum);
      expect(res1.success, isFalse);
      expect(res1.message, contains('invalid envelope structure'));

      final emptyChecksum = json.encode({
        'schema': 'jal_aushadhi_integrity_v1',
        'checksum': '   ',
        'payload': '{"test": 1}',
      });
      final res2 = await backup.restoreVault(emptyChecksum);
      expect(res2.success, isFalse);
      expect(res2.message, contains('checksum or payload is empty'));
    });

    test('detects 1-character bit-flip tamper in SHA-256 hash', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final exportJson = await backup.exportVault();
      final envelope = json.decode(exportJson) as Map<String, dynamic>;
      final originalHash = envelope['checksum'] as String;

      // Flip the first hexadecimal character (e.g. 'a' -> 'b')
      final flippedChar = originalHash[0] == 'a' ? 'b' : 'a';
      final tamperedHash = '$flippedChar${originalHash.substring(1)}';
      envelope['checksum'] = tamperedHash;

      final result = await backup.restoreVault(json.encode(envelope));
      expect(result.success, isFalse);
      expect(result.message, contains('checksum verification failed'));
    });

    test('rolls back and preserves existing data when valid hash wraps corrupted tables', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final backup = deps.backupService;
      final initialMeds = await deps.dbService.getMedicines();
      expect(initialMeds.isNotEmpty, isTrue);

      // Create an envelope with a valid SHA-256 hash, but where the payload has corrupted row data
      final corruptPayload = json.encode({
        'exportedAt': DateTime.now().toIso8601String(),
        'medicines': [
          {'invalid_column_that_does_not_exist': 'boom'},
        ],
      });
      final validHash = sha256.convert(utf8.encode(corruptPayload)).toString();

      final envelope = json.encode({
        'schema': 'jal_aushadhi_integrity_v1',
        'exportedAt': DateTime.now().toIso8601String(),
        'checksum': validHash,
        'payload': corruptPayload,
      });

      final result = await backup.restoreVault(envelope);
      expect(result.success, isFalse);
      expect(result.message, contains('database transaction failed'));

      // Verify original medicines are fully intact
      final medsAfter = await deps.dbService.getMedicines();
      expect(medsAfter.length, equals(initialMeds.length));
    });
  });

  group('Medicine Inventory & Frequency Boundary Resilience', () {
    test('stock never decrements below 0 when doses are logged at zero stock', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final repo = deps.medicineRepo;
      final zeroStockMed = Medicine(
        id: 'zero_med',
        name: 'zero stock med',
        dosage: '10',
        scheduledTime: '09:00',
        currentStock: 0,
        refillThreshold: 5,
        totalQuantity: 30,
        createdAt: DateTime.now(),
      );
      await repo.addMedicine(zeroStockMed);

      // 1. Take dose when currentStock is 0 -> stock remains 0
      await repo.takeDose(zeroStockMed);
      var fetched = (await repo.getMedicines()).firstWhere((m) => m.id == zeroStockMed.id);
      expect(fetched.currentStock, equals(0), reason: 'Stock must never become negative');

      // 2. Undo dose taken at 0 stock -> stock remains 0 (no artificial pill minted)
      final doseLog = (await repo.getTodayDoseLogs()).firstWhere((l) => l.medicineId == zeroStockMed.id);
      await repo.undoDose(fetched, doseLog);
      fetched = (await repo.getMedicines()).firstWhere((m) => m.id == zeroStockMed.id);
      expect(fetched.currentStock, equals(0), reason: 'Undoing zero-stock dose must not artificially inflate stock');

      // 3. Toggle 'taken' on zero-stock medicine -> stock remains 0
      await repo.toggleDose(fetched, 'taken');
      fetched = (await repo.getMedicines()).firstWhere((m) => m.id == zeroStockMed.id);
      expect(fetched.currentStock, equals(0));

      // 4. Untoggle 'taken' -> stock remains 0
      await repo.toggleDose(fetched, 'taken');
      fetched = (await repo.getMedicines()).firstWhere((m) => m.id == zeroStockMed.id);
      expect(fetched.currentStock, equals(0), reason: 'Untoggling zero-stock dose must preserve 0 inventory');
    });

    test('refillStock ignores negative and zero quantities', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final repo = deps.medicineRepo;
      final med = (await repo.getMedicines()).first;
      final initialStock = med.currentStock;

      // Zero refill
      await repo.refillStock(med, 0);
      var updated = (await repo.getMedicines()).firstWhere((m) => m.id == med.id);
      expect(updated.currentStock, equals(initialStock));

      // Negative refill attempt
      await repo.refillStock(med, -15);
      updated = (await repo.getMedicines()).firstWhere((m) => m.id == med.id);
      expect(updated.currentStock, equals(initialStock));

      // Valid positive refill
      await repo.refillStock(med, 20);
      updated = (await repo.getMedicines()).firstWhere((m) => m.id == med.id);
      expect(updated.currentStock, equals(initialStock + 20));
      expect(updated.totalQuantity, greaterThanOrEqualTo(updated.currentStock));
    });

    test('stockProgress handles totalQuantity zero and overflow safely', () {
      final zeroTotal = Medicine(
        id: 'zt',
        name: 'test',
        dosage: '5',
        scheduledTime: '08:00',
        currentStock: 10,
        totalQuantity: 0, // Zero total
        createdAt: DateTime.now(),
      );
      expect(zeroTotal.stockProgress, equals(0.0));

      final overStock = zeroTotal.copyWith(currentStock: 50, totalQuantity: 30);
      expect(overStock.stockProgress, equals(1.0)); // Clamped to 1.0

      final negativeStock = zeroTotal.copyWith(currentStock: -5, totalQuantity: 30);
      expect(negativeStock.stockProgress, equals(0.0)); // Clamped to 0.0
    });

    test('estimatedDaysLeft handles zero stock, daily, weekdays, and irregular frequencies', () {
      final base = Medicine(
        id: 'base',
        name: 'test',
        dosage: '10',
        scheduledTime: '08:00',
        currentStock: 0,
        createdAt: DateTime.now(),
      );

      // Zero stock
      expect(base.estimatedDaysLeft, equals(0));

      // Daily frequency: 1 dose per day
      final daily = base.copyWith(currentStock: 15, frequency: 'daily');
      expect(daily.estimatedDaysLeft, equals(15));

      // Weekday frequency: 5 doses/week -> factor 7/5 (1.4x)
      final weekdays = base.copyWith(currentStock: 10, frequency: 'weekdays');
      expect(weekdays.estimatedDaysLeft, equals(14));

      // Custom irregular frequency (3 days/week -> (8 * 7 / 3).ceil() = 19)
      final custom = base.copyWith(currentStock: 8, frequency: 'mon, wed, fri');
      expect(custom.estimatedDaysLeft, equals(19));
      expect(custom.isScheduledOn(DateTime(2026, 12, 14)), isTrue); // Monday
      expect(custom.isScheduledOn(DateTime(2026, 12, 15)), isFalse); // Tuesday

      // PRN / as needed has no deterministic daily supply exhaustion
      final prn = base.copyWith(currentStock: 10, frequency: 'as needed');
      expect(prn.estimatedDaysLeft, isNull);
      expect(prn.estimatedSupplyLabel, equals('prn'));
      expect(prn.isScheduledOn(DateTime(2026, 12, 14)), isFalse);
    });

    test('Medicine, DoseLog, and WaterLog preserve mixed-case fields across SQLite round-trips', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final now = DateTime(2026, 12, 17, 10, 30);
      final med = Medicine(
        id: 'mixed_med',
        name: 'Vitamin D3 (Cholecalciferol)',
        dosage: '1000',
        unit: 'IU',
        format: 'Capsule',
        scheduledTime: '08:00',
        foodTiming: 'With Breakfast',
        frequency: 'Daily',
        createdAt: now,
      );
      await deps.dbService.insertMedicine(med);

      final dose = DoseLog(
        id: 'mixed_dose',
        medicineId: med.id,
        medicineName: med.name,
        dosage: med.dosage,
        unit: med.unit,
        action: 'taken',
        timestamp: now,
        notes: 'Taken With Warm Water',
      );
      await deps.dbService.insertDoseWithStockTransaction(dose);

      final water = WaterLog(
        id: 'mixed_water',
        amountMl: 300,
        timestamp: now,
        mealContext: 'Post-Run Recovery',
      );
      await deps.dbService.insertWaterLog(water);

      final fetchedMed = (await deps.dbService.getMedicines())
          .firstWhere((m) => m.id == 'mixed_med');
      expect(fetchedMed.name, equals('Vitamin D3 (Cholecalciferol)'));
      expect(fetchedMed.unit, equals('IU'));
      expect(fetchedMed.foodTiming, equals('With Breakfast'));

      final fetchedDose = (await deps.dbService.getDoseLogs(date: now))
          .firstWhere((d) => d.id == 'mixed_dose');
      expect(fetchedDose.medicineName, equals('Vitamin D3 (Cholecalciferol)'));
      expect(fetchedDose.notes, equals('Taken With Warm Water'));

      final fetchedWater = (await deps.dbService.getWaterLogsForDate(now))
          .firstWhere((w) => w.id == 'mixed_water');
      expect(fetchedWater.mealContext, equals('Post-Run Recovery'));
    });

    test('getWeeklyAdherence counts unlogged scheduled doses and returns null when empty', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final repo = deps.medicineRepo;
      final db = await deps.dbService.database;

      // 1a. Empty vault -> no scheduled or logged doses -> null score (rendered as '--')
      await db.delete('dose_logs');
      await db.delete('medicines');
      var adherence = await repo.getWeeklyAdherence();
      expect(adherence['score'], isNull);
      expect(adherence['taken'], equals(0));
      expect(adherence['skipped'], equals(0));

      // 1b. Scheduled daily medicine created 6 days ago with 0 logs -> missed slots counted as 0%
      final oldDaily = Medicine(
        id: 'adh_old_daily',
        name: 'Metformin',
        dosage: '500',
        scheduledTime: '08:00',
        frequency: 'daily',
        createdAt: DateTime.now().subtract(const Duration(days: 6)),
      );
      await deps.dbService.insertMedicine(oldDaily);
      adherence = await repo.getWeeklyAdherence();
      expect(adherence['missed'], greaterThanOrEqualTo(6));
      expect(adherence['score'], equals(0));

      // 2. Single newly created med today: 3 taken, 1 skipped -> 75% adherence
      await db.delete('medicines');
      await db.delete('dose_logs');
      final now = DateTime.now();
      final medToday = Medicine(
        id: 'adh_today',
        name: 'Atorvastatin',
        dosage: '20',
        scheduledTime: '23:59',
        frequency: 'daily',
        currentStock: 10,
        createdAt: now,
      );
      await deps.dbService.insertMedicine(medToday);

      for (int i = 0; i < 3; i++) {
        await repo.takeDose(medToday);
      }
      await repo.skipDose(medToday, reason: 'fasting');

      adherence = await repo.getWeeklyAdherence(referenceTime: DateTime(now.year, now.month, now.day, 12, 0));
      expect(adherence['taken'], equals(3));
      expect(adherence['skipped'], equals(1));
      expect(adherence['score'], equals(75));

      // 3. 0 taken, 5 skipped -> 0% adherence
      await db.delete('dose_logs');
      for (int i = 0; i < 5; i++) {
        await repo.skipDose(medToday, reason: 'nausea');
      }
      adherence = await repo.getWeeklyAdherence(referenceTime: DateTime(now.year, now.month, now.day, 12, 0));
      expect(adherence['taken'], equals(0));
      expect(adherence['skipped'], equals(5));
      expect(adherence['score'], equals(0));
    });

    test('atomic dose transactions use live DB stock and deleteDoseLog clears snoozes', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('medicines');
      await db.delete('dose_logs');

      final repo = deps.medicineRepo;
      final staleMed = Medicine(
        id: 'atomic_med',
        name: 'Lisinopril',
        dosage: '10',
        scheduledTime: '08:00',
        currentStock: 10,
        createdAt: DateTime.now(),
      );
      await repo.addMedicine(staleMed);

      // Snooze then delete explicitly (undo)
      await repo.toggleDose(staleMed, 'snooze', snoozeMinutes: 15);
      var todayLogs = await repo.getTodayDoseLogs();
      expect(todayLogs.length, equals(1));
      expect(todayLogs.first.action, equals('snooze'));

      await repo.deleteDoseLog(todayLogs.first.id);
      todayLogs = await repo.getTodayDoseLogs();
      expect(todayLogs, isEmpty);

      // Repeated takeDose with staleMed object must decrement DB live stock cumulatively (10 -> 9 -> 8)
      await repo.takeDose(staleMed);
      await repo.takeDose(staleMed);
      final liveMed = (await repo.getMedicines()).firstWhere((m) => m.id == 'atomic_med');
      expect(liveMed.currentStock, equals(8));
    });

    test('DashboardViewModel filters scheduled meds and keeps side-effect parity with Water/Medicine ViewModels', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('medicines');
      await db.delete('dose_logs');
      await db.delete('water_logs');

      final trackingNotifications = _SpyNotificationService(deps.dbService);
      final trackingWidgets = _SpyWidgetSyncService(deps.dbService);
      final medRepo = MedicineRepository(
        dbService: deps.dbService,
        notificationService: trackingNotifications,
        widgetSyncService: trackingWidgets,
      );
      final dashVm = DashboardViewModel(
        dependencies: deps,
        medRepo: medRepo,
        notificationService: trackingNotifications,
        widgetSyncService: trackingWidgets,
      );

      final activeDaily = Medicine(
        id: 'd1',
        name: 'Daily Med',
        dosage: '10',
        scheduledTime: '08:00',
        frequency: 'daily',
        isActive: true,
        createdAt: DateTime.now(),
      );
      final pausedMed = Medicine(
        id: 'd2',
        name: 'Paused Med',
        dosage: '10',
        scheduledTime: '09:00',
        frequency: 'daily',
        isActive: false,
        createdAt: DateTime.now(),
      );
      final prnMed = Medicine(
        id: 'd3',
        name: 'PRN Med',
        dosage: '500',
        scheduledTime: '12:00',
        frequency: 'as needed',
        isActive: true,
        createdAt: DateTime.now(),
      );

      await dashVm.addMedicine(activeDaily);
      await medRepo.addMedicine(pausedMed);
      await medRepo.addMedicine(prnMed);
      await dashVm.loadDashboard();

      expect(dashVm.allMeds.length, equals(3));
      expect(dashVm.upcomingMeds.map((m) => m.id), equals(['d1']));
      expect(trackingNotifications.scheduledMedicineIds, contains('d1'));

      final waterLog = await dashVm.quickAddWater(300);
      expect(waterLog, isNotNull);
      expect(trackingNotifications.waterScheduleCalls, greaterThanOrEqualTo(1));
      expect(trackingWidgets.syncCalls, greaterThanOrEqualTo(1));

      await dashVm.deleteWaterLog(waterLog!.id);
      expect(trackingNotifications.waterScheduleCalls, greaterThanOrEqualTo(2));
      dashVm.dispose();
    });
  });

  group('Hydration Boundary & Cadence Invariants', () {
    test('logWater filters out negative and zero intake amounts', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final repo = deps.waterRepo;
      final initialLogs = await repo.getTodayLogs();

      // Negative intake
      final negLog = await repo.logWater(-250, mealContext: 'invalid');
      expect(negLog, isNull);

      // Zero intake
      final zeroLog = await repo.logWater(0, mealContext: 'zero');
      expect(zeroLog, isNull);

      final logsAfter = await repo.getTodayLogs();
      expect(logsAfter.length, equals(initialLogs.length),
          reason: 'Negative and zero water logs should never be stored in database');
    });

    test('computedDailyTargetMl accurately clamps and computes target across body metrics', () {
      // Standard adult: 68kg, 2100 kcal, moderate -> (68*35) + (21*15) + 200 = 2380 + 315 + 200 = 2895 -> round(50) = 2900
      const standard = UserSettings(
        bodyWeightKg: 68.0,
        calorieTarget: 2100,
        activityLevel: 'moderate',
      );
      expect(standard.computedDailyTargetMl, equals(2900));

      // Athlete: 85kg, 3200 kcal, intense -> (85*35) + (32*15) + 450 = 2975 + 480 + 450 = 3905 -> round(50) = 3900
      final athlete = standard.copyWith(
        bodyWeightKg: 85.0,
        calorieTarget: 3200,
        activityLevel: 'intense',
      );
      expect(athlete.computedDailyTargetMl, equals(3900));

      // Sedentary: 50kg, 1600 kcal, sedentary -> (50*35) + (16*15) + 0 = 1750 + 240 = 1990 -> round(50) = 2000
      final sedentary = standard.copyWith(
        bodyWeightKg: 50.0,
        calorieTarget: 1600,
        activityLevel: 'sedentary',
      );
      expect(sedentary.computedDailyTargetMl, equals(2000));
    });

    test('WaterViewModel dynamic cadence slots handles customized meal times and digestion pause', () async {
      final deps = createScopedTestDependencies();
      final waterRepo = deps.waterRepo;
      final settingsRepo = deps.settingsRepo;
      final vm = WaterViewModel(dependencies: deps, waterRepo: waterRepo, settingsRepo: settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      // Save custom user settings with 60-min digestion pause
      await settingsRepo.saveSettings(const UserSettings(
        wakeTime: '06:00',
        breakfastTime: '07:30',
        lunchTime: '12:30',
        dinnerTime: '19:30',
        sleepTime: '22:30',
        pauseAfterMealMinutes: 60,
      ));

      await vm.loadWaterData();
      final slots = vm.dynamicCadenceSlots;
      expect(slots.length, greaterThanOrEqualTo(7));

      // Verify all slots have valid non-empty time labels
      for (final slot in slots) {
        expect(slot.scheduledTime.contains(':'), isTrue);
        expect(slot.label.isNotEmpty, isTrue);
      }

      // Verify buffer pause slots reflect 60-minute duration
      final pauses = slots.where((s) => s.isBuffer).toList();
      expect(pauses.isNotEmpty, isTrue);
      expect(pauses.first.bufferLabel, contains('pause'));
    });
  });

  group('ClinicalReportService Offline PDF Generation Boundaries', () {
    test('generates valid PDF when medicine list is completely empty', () async {
      final pdfDoc = await ClinicalReportService.instance.generatePdf(
        medicines: [],
        doseLogs: [],
        adherence: {'score': 100, 'taken': 0, 'snoozed': 0, 'skipped': 0},
        settings: const UserSettings(),
      );

      final bytes = await pdfDoc.save();
      expect(bytes.isNotEmpty, isTrue);
      final header = String.fromCharCodes(bytes.take(4));
      expect(header, equals('%PDF'));
    });

    test('generates valid PDF with extreme adherence (0% and 100%) and long medicine names', () async {
      final longNameMed = Medicine(
        id: 'long_med',
        name: 'acetylsalicylic acid enteric coated extended release cardiovascular formula',
        dosage: '81.25',
        unit: 'milligrams',
        format: 'extended-release tablet',
        scheduledTime: '07:45',
        foodTiming: 'with breakfast and full glass of water',
        frequency: 'every Monday, Wednesday, Friday, and Sunday morning',
        currentStock: 120,
        refillThreshold: 14,
        totalQuantity: 180,
        isCritical: true,
        createdAt: DateTime.now(),
      );

      final sampleLogs = [
        DoseLog(
          id: 'dl_1',
          medicineId: longNameMed.id,
          medicineName: longNameMed.name,
          dosage: longNameMed.dosage,
          unit: longNameMed.unit,
          action: 'taken',
          timestamp: DateTime.now(),
          notes: 'tolerated well with oat milk porridge',
        ),
        DoseLog(
          id: 'dl_2',
          medicineId: longNameMed.id,
          medicineName: longNameMed.name,
          dosage: longNameMed.dosage,
          unit: longNameMed.unit,
          action: 'skip',
          timestamp: DateTime.now().subtract(const Duration(days: 1)),
          notes: null, // Null notes boundary test
        ),
      ];

      // Test with 0% adherence
      final zeroPdf = await ClinicalReportService.instance.generatePdf(
        medicines: [longNameMed],
        doseLogs: sampleLogs,
        adherence: {'score': 0, 'taken': 0, 'snoozed': 2, 'skipped': 8},
        settings: const UserSettings(),
      );
      final zeroBytes = await zeroPdf.save();
      expect(String.fromCharCodes(zeroBytes.take(4)), equals('%PDF'));

      // Test with 100% adherence and empty adherence map fallback
      final hundredPdf = await ClinicalReportService.instance.generatePdf(
        medicines: [longNameMed],
        doseLogs: sampleLogs,
        adherence: {},
        settings: const UserSettings(),
      );
      final hundredBytes = await hundredPdf.save();
      expect(String.fromCharCodes(hundredBytes.take(4)), equals('%PDF'));

      // Missing adherence score must format as '--' instead of a fabricated score
      expect(ClinicalReportService.formatAdherenceScore({}), equals('--'));
      expect(ClinicalReportService.formatAdherenceScore({'score': 88}), equals('88%'));

      // Active vs paused split and newest-first log sorting
      final pausedMed = Medicine(
        id: 'paused_med',
        name: 'paused drug',
        dosage: '10',
        unit: 'mg',
        scheduledTime: '08:00',
        isActive: false,
        createdAt: DateTime.now(),
      );
      final prepared = ClinicalReportService.prepareReportData(
        medicines: [longNameMed, pausedMed],
        doseLogs: [sampleLogs[1], sampleLogs[0]],
      );
      expect(prepared.activeMedicines.map((m) => m.id), equals([longNameMed.id]));
      expect(prepared.pausedMedicines.map((m) => m.id), equals(['paused_med']));
      expect(prepared.sortedLogs.first.id, equals('dl_1'));
    });
  });
}

class _SpyNotificationService extends NotificationService {
  _SpyNotificationService(LocalDbService dbService)
      : super(
          dbService: dbService,
          scheduleService: HydrationScheduleService.instance,
          vibrationService: VibrationService.instance,
          widgetSyncService: _SpyWidgetSyncService(dbService),
          waterRepo: WaterRepository(dbService: dbService),
          isTestOverride: true,
        );

  final List<String> scheduledMedicineIds = [];
  int waterScheduleCalls = 0;

  @override
  Future<void> scheduleMedicineReminder(Medicine med, {bool? soundEnabled}) async {
    scheduledMedicineIds.add(med.id);
  }

  @override
  Future<void> scheduleAllWaterCadence(UserSettings settings, [List<WaterLog>? todayLogs]) async {
    waterScheduleCalls++;
  }
}

class _SpyWidgetSyncService extends WidgetSyncService {
  _SpyWidgetSyncService(LocalDbService dbService)
      : super(
          dbService: dbService,
          scheduleService: HydrationScheduleService.instance,
          isTestOverride: true,
        );

  int syncCalls = 0;

  @override
  Future<void> syncWidgets() async {
    syncCalls++;
  }
}
