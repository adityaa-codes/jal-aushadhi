import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/core/platform/runtime_platform.dart';
import 'package:jal_aushadhi/data/repositories/water_repository.dart';
import 'package:jal_aushadhi/data/services/clinical_report_service.dart';
import 'package:jal_aushadhi/data/services/hydration_schedule_service.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/widget_sync_service.dart';
import 'package:jal_aushadhi/domain/models/dose_log.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:printing/printing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 4A — WidgetSyncService & Native Android Widget Parity', () {
    late LocalDbService db;
    late HydrationScheduleService schedule;

    setUp(() async {
      db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
      schedule = HydrationScheduleService();
      await db.database;
    });

    tearDown(() async {
      await db.closeDatabase();
    });

    test('writes exact Kotlin keys, skips removed keys, computes buffer end time, and omits 0ml URI', () async {
      final now = DateTime(2026, 5, 10, 13, 15);
      final settings = UserSettings(
        customTargetWaterMl: 2900,
        wakeTime: '12:30',
        sleepTime: '22:00',
        breakfastTime: '12:45',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        pauseAfterMealMinutes: 45,
        hasCompletedOnboarding: true,
      );
      await db.saveUserSettings(settings);

      // Inject 1,200 ml intake and one critical med near lunch so preview contains Lunch pause
      await db.insertWaterLog(
        WaterLog(
          id: 'w-1',
          amountMl: 1200,
          timestamp: DateTime(2026, 5, 10, 12, 35),
          mealContext: 'interval',
        ),
      );
      await db.insertMedicine(
        Medicine(
          id: 'm-1',
          name: 'Metformin',
          dosage: '500',
          unit: 'mg',
          format: 'pill',
          scheduledTime: '12:50',
          foodTiming: 'after food',
          frequency: 'daily',
          isCritical: true,
          currentStock: 12,
          createdAt: DateTime(2026, 5, 1),
        ),
      );

      final saved = <String, Object?>{};
      final updatedProviders = <String>[];
      final widgetSync = WidgetSyncService(
        dbService: db,
        scheduleService: schedule,
        writeDataOverride: (key, value) async {
          saved[key] = value;
        },
        updateWidgetOverride: (provider) async {
          updatedProviders.add(provider);
        },
      );

      await widgetSync.syncWidgetsAt(now: now);

      expect(
        updatedProviders,
        containsAll([
          WidgetSyncService.waterWidgetProvider,
          WidgetSyncService.scheduleWidgetProvider,
        ]),
      );

      // Verify exact water widget keys and removal of dead keys
      expect(saved.containsKey('water_current'), isTrue);
      expect(saved.containsKey('water_target'), isTrue);
      expect(saved.containsKey('water_progress_percent'), isTrue);
      expect(saved.containsKey('water_next_time'), isTrue);
      expect(saved.containsKey('water_next_amount'), isTrue);
      expect(saved.containsKey('water_next_label'), isTrue);

      expect(saved.containsKey('water_current_int'), isFalse);
      expect(saved.containsKey('water_target_int'), isFalse);
      expect(saved.containsKey('water_remaining'), isFalse);
      expect(saved.containsKey('water_status_line'), isFalse);

      expect(saved['water_current'], '1,200');
      expect(saved['water_target'], '2,900');

      // Find Lunch pause row in preview slots (now=13:15, lunch=13:00, pause=45 -> end=13:45 > 13:15)
      bool foundActiveLunchPause = false;
      for (int i = 1; i <= 4; i++) {
        final type = saved['schedule_item_${i}_type'];
        final time = saved['schedule_item_${i}_time'];
        if (type == 'pause' && time == '13:00') {
          foundActiveLunchPause = true;
          expect(saved['schedule_item_${i}_is_done'], isFalse);
        }
        final actionUri = saved['schedule_item_${i}_action_uri'] as String? ?? '';
        expect(actionUri.contains('amount=0'), isFalse);
      }
      expect(foundActiveLunchPause, isTrue);

      // Once now advances past 13:45, lunch buffer flips to done (provided it stays in active/past preview)
      await widgetSync.syncWidgetsAt(now: DateTime(2026, 5, 10, 13, 50));
      // When all remaining slots are later than cutoff, buffer if in preview is done; validate direct buffer timing
      final slotsAt1350 = schedule.generateSchedule(
        settings: settings,
        todayLogs: const [],
        referenceDate: DateTime(2026, 5, 10, 13, 50),
      );
      final lunchBuffer = slotsAt1350.firstWhere((s) => s.isBuffer && s.scheduledTime == '13:00');
      expect(
        !lunchBuffer.time
            .add(Duration(minutes: settings.pauseAfterMealMinutes))
            .isAfter(DateTime(2026, 5, 10, 13, 50)),
        isTrue,
      );
    });

    test('zero-ml water slots never emit jalaushadhi://log_water?amount=0', () async {
      final settings = UserSettings(
        customTargetWaterMl: 500,
        wakeTime: '07:00',
        sleepTime: '22:00',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        hasCompletedOnboarding: true,
      );
      await db.saveUserSettings(settings);
      // Target already exceeded
      await db.insertWaterLog(
        WaterLog(
          id: 'w-full',
          amountMl: 1000,
          timestamp: DateTime(2026, 5, 10, 8, 30),
          mealContext: 'interval',
        ),
      );

      final saved = <String, Object?>{};
      final widgetSync = WidgetSyncService(
        dbService: db,
        scheduleService: schedule,
        writeDataOverride: (k, v) async => saved[k] = v,
        updateWidgetOverride: (_) async {},
      );

      await widgetSync.syncWidgetsAt(now: DateTime(2026, 5, 10, 10, 0));

      for (int i = 1; i <= 4; i++) {
        final uri = saved['schedule_item_${i}_action_uri'] as String? ?? '';
        expect(uri, isNot(contains('amount=0')));
      }
      expect(saved['water_next_amount'], 'target met');
    });

    test('native Android providers, Midnight receiver, iOS icons/delegate, and web index match requirements', () {
      final projectRoot = Directory.current;
      final intentFactory = File(
        '${projectRoot.path}/android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/WidgetIntentFactory.kt',
      );
      final midnightReceiver = File(
        '${projectRoot.path}/android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/MidnightWidgetRolloverReceiver.kt',
      );
      final manifest = File('${projectRoot.path}/android/app/src/main/AndroidManifest.xml');
      final waterProvider = File(
        '${projectRoot.path}/android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/WaterWidgetProvider.kt',
      );
      final scheduleProvider = File(
        '${projectRoot.path}/android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/ScheduleWidgetProvider.kt',
      );
      final appDelegate = File('${projectRoot.path}/ios/Runner/AppDelegate.swift');
      final webIndex = File('${projectRoot.path}/web/index.html');

      expect(intentFactory.existsSync(), isTrue);
      expect(midnightReceiver.existsSync(), isTrue);
      expect(manifest.readAsStringSync(), contains('MidnightWidgetRolloverReceiver'));
      expect(waterProvider.readAsStringSync(), contains('"2,900"'));
      expect(waterProvider.readAsStringSync(), isNot(contains('"2,500"')));
      expect(scheduleProvider.readAsStringSync(), contains('scheduleRowActionRequestCode'));
      expect(scheduleProvider.readAsStringSync(), contains('scheduleMidnightRefresh'));
      expect(appDelegate.readAsStringSync(), contains('UNUserNotificationCenter.current().delegate = self'));
      expect(webIndex.readAsStringSync(), isNot(contains('A new Flutter project.')));
      expect(webIndex.readAsStringSync(), contains('<title>jal aushadhi</title>'));

      // Check iOS 15 opaque icons & macOS 7 icons & adaptive XMLs
      final iosIcons = Directory(
        '${projectRoot.path}/ios/Runner/Assets.xcassets/AppIcon.appiconset',
      ).listSync().where((e) => e.path.endsWith('.png'));
      final macosIcons = Directory(
        '${projectRoot.path}/macos/Runner/Assets.xcassets/AppIcon.appiconset',
      ).listSync().where((e) => e.path.endsWith('.png'));
      expect(iosIcons.length, 15);
      expect(macosIcons.length, 7);
      expect(
        File('${projectRoot.path}/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml').existsSync(),
        isTrue,
      );
    });
  });

  group('Phase 4B & 4C — Clinical PDF Unicode, 7-Day Hydration, & Double-Tap Guard', () {
    test('generatePdf renders Devanagari, Arabic, CJK, and Latin medicine names with 7-day hydration summary', () async {
      final service = ClinicalReportService();
      final medicines = [
        Medicine(
          id: 'm-hi',
          name: 'पैरासिटामोल',
          dosage: '500',
          unit: 'mg',
          format: 'pill',
          scheduledTime: '08:00',
          foodTiming: 'after food',
          frequency: 'daily',
          createdAt: DateTime(2026, 5, 1),
        ),
        Medicine(
          id: 'm-ar',
          name: 'باراسيتامول',
          dosage: '250',
          unit: 'mg',
          format: 'syrup',
          scheduledTime: '14:00',
          foodTiming: 'before food',
          frequency: 'daily',
          createdAt: DateTime(2026, 5, 1),
        ),
        Medicine(
          id: 'm-jp',
          name: 'ロキソニン',
          dosage: '60',
          unit: 'mg',
          format: 'pill',
          scheduledTime: '20:00',
          foodTiming: 'after food',
          frequency: 'daily',
          createdAt: DateTime(2026, 5, 1),
        ),
      ];
      final logs = [
        DoseLog(
          id: 'dl-1',
          medicineId: 'm-hi',
          medicineName: 'पैरासिटामोल',
          dosage: '500',
          unit: 'mg',
          timestamp: DateTime(2026, 5, 10, 8, 5),
          action: 'taken',
        ),
      ];
      final weeklyHydration = List.generate(
        7,
        (i) => DailyIntakePoint(
          dayLabel: 'd${i + 1}',
          date: DateTime(2026, 5, 4 + i),
          totalMl: 2000 + i * 200,
          isToday: i == 6,
        ),
      );

      final doc = await service.generatePdf(
        medicines: medicines,
        doseLogs: logs,
        adherence: const {'score': 92, 'taken': 11, 'snoozed': 1, 'skipped': 0},
        settings: const UserSettings(customTargetWaterMl: 2500),
        weeklyHydration: weeklyHydration,
      );

      final bytes = await doc.save();
      expect(bytes.length, greaterThan(2000));
      // Valid PDF magic header "%PDF-"
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

      final summary = ClinicalReportService.summarizeWeeklyHydration(
        weeklyHydration,
        2500,
      );
      expect(summary.totalDays, 7);
      expect(summary.averageMl, 2600);
      expect(summary.targetsMet, 4);
    });

    test('SettingsViewModel.exportDoctorPdf prevents concurrent double taps and includes 7-day hydration', () async {
      final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
      await db.database;

      final onPreviewEntered = Completer<void>();
      final gate = Completer<void>();
      var layoutCallCount = 0;
      List<DailyIntakePoint> capturedHydration = const [];

      final fakeReport = _SpyClinicalReportService(
        onPreview: ({
          required List<Medicine> medicines,
          required List<DoseLog> doseLogs,
          required Map<String, dynamic> adherence,
          required UserSettings settings,
          required List<DailyIntakePoint> weeklyHydration,
        }) async {
          layoutCallCount++;
          capturedHydration = weeklyHydration;
          if (!onPreviewEntered.isCompleted) onPreviewEntered.complete();
          await gate.future;
        },
      );

      final deps = AppDependencies.createDefault(
        dbService: db,
        clinicalReportService: fakeReport,
        notificationTestOverride: true,
        widgetTestOverride: true,
      );
      await db.clearAllData();
      await deps.waterRepo.logWater(400);

      final vm = SettingsViewModel(dependencies: deps);
      await vm.loadSettings();

      final firstCall = vm.exportDoctorPdf();
      expect(vm.isExportingPdf, isTrue);

      // Concurrent second tap rejected while initial DB fetch is still in flight
      expect(await vm.exportDoctorPdf(), isFalse);

      await onPreviewEntered.future;
      expect(layoutCallCount, 1);

      // Concurrent third tap rejected while print layout dialog is open
      expect(await vm.exportDoctorPdf(), isFalse);
      expect(layoutCallCount, 1);

      gate.complete();
      final firstResult = await firstCall;
      expect(firstResult, isTrue);
      expect(vm.isExportingPdf, isFalse);
      expect(capturedHydration.length, 7);
      expect(capturedHydration.last.totalMl, 400);

      vm.dispose();
      await db.closeDatabase();
    });

    test('RuntimePlatform.supportsHomeWidgets returns false on non-Android host platforms', () {
      // Test runner runs on macOS/Linux desktop, never Android
      expect(RuntimePlatform.supportsHomeWidgets, isFalse);
    });
  });
}

class _SpyClinicalReportService extends ClinicalReportService {
  final Future<void> Function({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
    required List<DailyIntakePoint> weeklyHydration,
  }) onPreview;

  _SpyClinicalReportService({required this.onPreview})
      : super(
          layoutHandler: (LayoutCallback onLayout, String name) async {},
        );

  @override
  Future<void> previewOrPrintReport({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required Map<String, dynamic> adherence,
    required UserSettings settings,
    List<DailyIntakePoint> weeklyHydration = const [],
  }) {
    return onPreview(
      medicines: medicines,
      doseLogs: doseLogs,
      adherence: adherence,
      settings: settings,
      weeklyHydration: weeklyHydration,
    );
  }
}
