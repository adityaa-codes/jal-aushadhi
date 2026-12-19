import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/data/services/hydration_schedule_service.dart';
import 'package:jal_aushadhi/data/services/widget_sync_service.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('HydrationScheduleService - Smart Circadian Water Fulfillment', () {
    test('Guarantees 100% daily target fulfillment for default adult settings', () {
      const settings = UserSettings(
        wakeTime: '07:00',
        sleepTime: '23:00',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        bodyWeightKg: 68.0,
        calorieTarget: 2100,
        activityLevel: 'moderate',
      );

      final target = settings.effectiveDailyTargetMl;
      expect(target, greaterThanOrEqualTo(2400));

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );

      final drinkingSlots = slots.where((s) => !s.isBuffer).toList();
      final totalScheduledMl = drinkingSlots.fold<int>(0, (sum, s) => sum + s.recommendedMl);

      // The scheduled water intake MUST meet the user's daily water intake target exactly!
      expect(totalScheduledMl, equals(target), reason: 'Scheduled slots must sum to daily target');

      // Check slot count is sufficient across 16 waking hours (at least 8 drinking slots)
      expect(drinkingSlots.length, greaterThanOrEqualTo(8));

      // Wake-up kickstart is allocated
      final wakeSlot = drinkingSlots.firstWhere((s) => s.label == 'wake-up');
      expect(wakeSlot.recommendedMl, greaterThanOrEqualTo(300));

      // Pre-sleep taper is controlled to prevent nocturia
      final preSleepSlot = drinkingSlots.firstWhere((s) => s.label == 'pre-sleep');
      expect(preSleepSlot.recommendedMl, lessThanOrEqualTo(250));
    });

    test('Guarantees exact sum for high water intake targets (e.g. 3500ml athlete)', () {
      const settings = UserSettings(
        customTargetWaterMl: 3500,
        wakeTime: '06:30',
        sleepTime: '23:30',
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );
      final drinkingSlots = slots.where((s) => !s.isBuffer).toList();
      final totalScheduledMl = drinkingSlots.fold<int>(0, (sum, s) => sum + s.recommendedMl);

      expect(totalScheduledMl, equals(3500));
    });

    test('Guarantees exact sum for compact schedules (e.g. 2000ml target)', () {
      const settings = UserSettings(
        customTargetWaterMl: 2000,
        wakeTime: '08:00',
        sleepTime: '22:00',
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );
      final drinkingSlots = slots.where((s) => !s.isBuffer).toList();
      final totalScheduledMl = drinkingSlots.fold<int>(0, (sum, s) => sum + s.recommendedMl);

      expect(totalScheduledMl, equals(2000));
    });

    test('Long afternoon interval (5h+) generates 3 steady hydration slots', () {
      const settings = UserSettings(
        lunchTime: '13:00',
        pauseAfterMealMinutes: 45, // lunch pause ends 13:45
        dinnerTime: '20:00',
        pauseBeforeMealMinutes: 30, // dinner pause starts 19:30
        // Window is 13:45 to 19:30 = 5h 45m!
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );
      final labels = slots.map((s) => s.label).toList();

      expect(labels, contains('early-afternoon'));
      expect(labels, contains('mid-afternoon'));
      expect(labels, contains('late-afternoon'));
    });

    test('Matches logged water intake to appropriate slot', () {
      const settings = UserSettings(wakeTime: '07:00');
      final todayLogs = [
        WaterLog(
          id: 'wl_1',
          amountMl: 350,
          timestamp: DateTime.now(),
          mealContext: 'wake-up',
        ),
      ];

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        todayLogs: todayLogs,
      );

      final wakeSlot = slots.firstWhere((s) => s.label == 'wake-up');
      expect(wakeSlot.isLogged, isTrue);
      expect(wakeSlot.matchedLog?.id, equals('wl_1'));
    });

    test('Adaptive catch-up reallocates missed morning water to afternoon slots guaranteeing target', () {
      const settings = UserSettings(
        wakeTime: '07:00',
        sleepTime: '23:00',
        breakfastTime: '09:30',
        lunchTime: '13:30',
        dinnerTime: '21:00',
        bodyWeightKg: 81.0,
        calorieTarget: 1900,
        activityLevel: 'sedentary',
        pauseBeforeMealMinutes: 15,
        pauseAfterMealMinutes: 15,
      );

      final target = settings.effectiveDailyTargetMl; // 3100 ml
      // Simulate user opening app at 15:15 PM with 0 ml logged so far
      final afternoonTime = DateTime(2026, 10, 20, 15, 15);
      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        todayLogs: const [],
        referenceDate: afternoonTime,
      );

      final missedSlots = slots.where((s) => s.isMissed).toList();
      final activeSlots = slots.where((s) => !s.isBuffer && !s.isLogged && !s.isMissed).toList();

      expect(missedSlots, isNotEmpty, reason: 'Morning slots should be recognized as missed');
      expect(activeSlots, isNotEmpty, reason: 'Afternoon and evening slots must be active');

      // The active slots must sum up to the full remaining deficit (3100ml)
      final activeSum = activeSlots.fold<int>(0, (sum, s) => sum + s.recommendedMl);
      expect(activeSum, equals(target), reason: 'Active remaining slots must cover 100% of remaining target');

      // Adaptive densification or increased volumes applied
      final catchUpSlots = activeSlots.where((s) => s.isCatchUp).toList();
      expect(catchUpSlots, isNotEmpty, reason: 'Catch-up slots must be activated');
    });

    test('Handles overnight sleepTime without dropping pre-sleep slot', () {
      const overnight = UserSettings(
        wakeTime: '07:00',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:30',
        sleepTime: '01:00',
        customTargetWaterMl: 2800,
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: overnight,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );
      final drinking = slots.where((s) => !s.isBuffer).toList();
      final totalMl = drinking.fold<int>(0, (sum, s) => sum + s.recommendedMl);
      final preSleep = drinking.firstWhere((s) => s.label == 'pre-sleep');

      expect(totalMl, equals(2800));
      expect(preSleep.scheduledTime, equals('00:00'));
      expect(preSleep.time.day, equals(21));
      expect(preSleep.recommendedMl, lessThanOrEqualTo(250));
    });

    test('Respects pauseBeforeMealMinutes == 0 without substituting 15m', () {
      const settings = UserSettings(
        wakeTime: '07:00',
        breakfastTime: '08:30',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        sleepTime: '23:00',
        pauseBeforeMealMinutes: 0,
        pauseAfterMealMinutes: 30,
        customTargetWaterMl: 2400,
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        referenceDate: DateTime(2026, 10, 20, 7, 0),
      );
      final preLunch = slots.firstWhere((s) => s.label == 'pre-lunch');
      expect(preLunch.scheduledTime, equals('13:00'));
      expect(preLunch.note, startsWith('pre-meal'));
    });

    test('Converges exact allocation for non-50-multiple deficits while preserving 250 ml pre-sleep cap', () {
      const settings = UserSettings(
        wakeTime: '07:00',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        sleepTime: '23:00',
        customTargetWaterMl: 2130,
      );
      final morningLog = WaterLog(
        id: 'odd_log',
        amountMl: 185,
        timestamp: DateTime(2026, 10, 20, 7, 5),
        mealContext: 'wake-up',
      );

      final slots = HydrationScheduleService.instance.generateSchedule(
        settings: settings,
        todayLogs: [morningLog],
        referenceDate: DateTime(2026, 10, 20, 15, 15),
      );
      final activeSlots = slots.where((s) => !s.isBuffer && !s.isLogged && !s.isMissed).toList();
      final activeSum = activeSlots.fold<int>(0, (sum, s) => sum + s.recommendedMl);
      final preSleep = activeSlots.firstWhere((s) => s.label == 'pre-sleep');

      expect(activeSum, equals(2130 - 185));
      expect(preSleep.recommendedMl, lessThanOrEqualTo(250));
    });
  });

  group('MedicineRepository - Repeat Snooze Fix', () {
    test('Tapping snooze again extends snooze alert instead of deleting log', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final medRepo = deps.medicineRepo;
      final med = Medicine(
        id: 'test_med_1',
        name: 'metformin',
        dosage: '500',
        unit: 'mg',
        format: 'pill',
        scheduledTime: '08:00',
        foodTiming: 'after food',
        frequency: 'daily',
        currentStock: 10,
        refillThreshold: 5,
        totalQuantity: 30,
        createdAt: DateTime.now(),
      );

      await medRepo.addMedicine(med);

      // 1st snooze tap
      await medRepo.toggleDose(med, 'snooze', snoozeMinutes: 15);
      var logs = await medRepo.getTodayDoseLogs();
      var medLogs = logs.where((l) => l.medicineId == med.id).toList();
      expect(medLogs.length, equals(1));
      expect(medLogs.first.action, equals('snooze'));
      expect(medLogs.first.notes, contains('15m'));

      // 2nd snooze tap: Should EXTEND snooze to 30m, NOT untoggle/delete
      await medRepo.toggleDose(med, 'snooze', snoozeMinutes: 30);
      logs = await medRepo.getTodayDoseLogs();
      medLogs = logs.where((l) => l.medicineId == med.id).toList();
      expect(medLogs.length, equals(1), reason: 'Log should not be deleted on repeated snooze');
      expect(medLogs.first.action, equals('snooze'));
      expect(medLogs.first.notes, contains('30m'));

      // Tapping taken: switches from snooze to taken
      await medRepo.toggleDose(med, 'taken');
      logs = await medRepo.getTodayDoseLogs();
      medLogs = logs.where((l) => l.medicineId == med.id).toList();
      expect(medLogs.length, equals(1));
      expect(medLogs.first.action, equals('taken'));
    });
  });

  group('WidgetSyncService - State & Serialization Safety', () {
    test('syncWidgets runs gracefully and safely in test environment', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final widgetSync = deps.widgetSyncService;
      await widgetSync.init();
      await widgetSync.syncWidgets();
      expect(widgetSync.isTest, isTrue);
    });

    test('homeWidgetBackgroundCallback handles log_water and log_med URIs', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      // 1. Test log_water URI
      final initialLogs = await deps.dbService.getWaterLogsForDate(DateTime.now());
      final initialWaterCount = initialLogs.length;

      await dispatchHomeWidgetUri(deps, Uri.parse('jalaushadhi://log_water?amount=250'));
      final afterWaterLogs = await deps.dbService.getWaterLogsForDate(DateTime.now());
      expect(afterWaterLogs.length, equals(initialWaterCount + 1));
      final widgetLog = afterWaterLogs.firstWhere((l) => l.mealContext == 'widget-quick-log');
      expect(widgetLog.amountMl, equals(250));

      // 2. Test log_med URI
      final med = Medicine(
        id: 'bg_test_med',
        name: 'atorvastatin',
        dosage: '20',
        unit: 'mg',
        format: 'pill',
        scheduledTime: '21:00',
        foodTiming: 'after dinner',
        frequency: 'daily',
        currentStock: 10,
        refillThreshold: 3,
        totalQuantity: 30,
        createdAt: DateTime.now(),
      );
      await deps.dbService.insertMedicine(med);

      await dispatchHomeWidgetUri(deps, Uri.parse('jalaushadhi://log_med?med_id=bg_test_med&action=taken'));
      final doseLogs = await deps.dbService.getDoseLogs(date: DateTime.now());
      final takenLog = doseLogs.firstWhere((d) => d.medicineId == 'bg_test_med');
      expect(takenLog.action, equals('taken'));

      // Check stock decremented
      final updatedMed = (await deps.dbService.getMedicines()).firstWhere((m) => m.id == 'bg_test_med');
      expect(updatedMed.currentStock, equals(9));
    });

    test('refresh_widgets URI repopulates water and schedule widget preferences', () async {
      final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
      final saved = <String, Object?>{};
      final updatedProviders = <String>[];
      final schedule = HydrationScheduleService();
      final widgetSync = WidgetSyncService(
        dbService: db,
        scheduleService: schedule,
        isTestOverride: true,
        writeDataOverride: (key, value) async => saved[key] = value,
        updateWidgetOverride: (name) async => updatedProviders.add(name),
      );
      final deps = AppDependencies.createDefault(
        dbService: db,
        scheduleService: schedule,
        widgetSyncService: widgetSync,
        notificationTestOverride: true,
        widgetTestOverride: true,
      );
      addTearDown(() => disposeScopedTestDependencies(deps));

      await deps.dbService.database;
      await deps.dbService.insertMedicine(
        Medicine(
          id: 'midnight_med_1',
          name: 'metformin',
          dosage: '500',
          unit: 'mg',
          format: 'pill',
          scheduledTime: '08:30',
          foodTiming: 'after breakfast',
          frequency: 'daily',
          currentStock: 14,
          refillThreshold: 5,
          totalQuantity: 30,
          createdAt: DateTime.now(),
        ),
      );

      await dispatchHomeWidgetUri(deps, Uri.parse('jalaushadhi://refresh_widgets'));

      expect(saved['water_target'], isA<String>());
      expect((saved['water_target'] as String).isNotEmpty, isTrue);
      expect(saved['schedule_date'], isA<String>());
      expect((saved['schedule_date'] as String).isNotEmpty, isTrue);
      expect(saved['schedule_count'], isA<int>());
      expect(saved['schedule_count'] as int, greaterThan(0));
      expect(saved['schedule_item_1_title'], isA<String>());
      expect((saved['schedule_item_1_title'] as String).isNotEmpty, isTrue);
      expect(
        updatedProviders,
        containsAll(<String>['WaterWidgetProvider', 'ScheduleWidgetProvider']),
      );
    });
  });
}
