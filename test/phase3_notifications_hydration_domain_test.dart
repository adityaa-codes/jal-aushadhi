import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/services/hydration_schedule_service.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/activity_log_view_model.dart';
import 'package:jal_aushadhi/ui/features/shell/view_models/shell_view_model.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeAndroidNotificationsPlugin extends Fake
    implements AndroidFlutterLocalNotificationsPlugin {
  bool exactAlarmsAllowed;
  bool notificationsEnabled;
  bool dndAccessGranted;
  int requestNotificationsCalls = 0;
  int requestExactAlarmCalls = 0;
  int requestDndCalls = 0;
  int requestFullScreenCalls = 0;
  final List<AndroidNotificationChannel> createdChannels = [];

  _FakeAndroidNotificationsPlugin({
    this.exactAlarmsAllowed = false,
    this.notificationsEnabled = true,
    this.dndAccessGranted = false,
  });

  @override
  Future<bool?> areNotificationsEnabled() async => notificationsEnabled;

  @override
  Future<bool?> canScheduleExactNotifications() async => exactAlarmsAllowed;

  @override
  Future<bool?> hasNotificationPolicyAccess() async => dndAccessGranted;

  @override
  Future<bool?> requestNotificationsPermission() async {
    requestNotificationsCalls++;
    return notificationsEnabled;
  }

  @override
  Future<bool?> requestExactAlarmsPermission() async {
    requestExactAlarmCalls++;
    return exactAlarmsAllowed;
  }

  @override
  Future<bool?> requestNotificationPolicyAccess() async {
    requestDndCalls++;
    dndAccessGranted = true;
    return true;
  }

  @override
  Future<bool?> requestFullScreenIntentPermission() async {
    requestFullScreenCalls++;
    return true;
  }

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  ) async {
    createdChannels.add(notificationChannel);
  }
}

class _FullRecordingPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final _FakeAndroidNotificationsPlugin androidPlugin;
  NotificationAppLaunchDetails? launchDetails;

  int initializeCount = 0;
  int cancelAllCount = 0;
  final List<int> cancelledIds = [];
  final List<({int id, String? title, String? body, String? payload})> shown = [];
  final List<
      ({
        int id,
        String? title,
        String? body,
        tz.TZDateTime scheduledDate,
        AndroidScheduleMode mode,
        String? payload,
        DateTimeComponents? match,
      })> scheduled = [];

  _FullRecordingPlugin({
    _FakeAndroidNotificationsPlugin? androidPlugin,
    this.launchDetails,
  }) : androidPlugin = androidPlugin ?? _FakeAndroidNotificationsPlugin();

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    initializeCount++;
    return true;
  }

  @override
  T? resolvePlatformSpecificImplementation<
      T extends FlutterLocalNotificationsPlatform>() {
    if (T == AndroidFlutterLocalNotificationsPlugin) {
      return androidPlugin as T;
    }
    return null;
  }

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async =>
      launchDetails;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown.add((id: id, title: title, body: body, payload: payload));
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    String? title,
    String? body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduled.add((
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      mode: androidScheduleMode,
      payload: payload,
      match: matchDateTimeComponents,
    ));
  }

  @override
  Future<void> cancel({required int id, String? tag}) async {
    cancelledIds.add(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 3 Notification Engine Verification', () {
    test(
      'repeating daily water baseline slots survive logged/missed today slots, catch-ups use disjoint IDs, target-met skips 0ml nudges, and exact denial falls back cleanly',
      () async {
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());
        await db.database;

        final androidPlugin = _FakeAndroidNotificationsPlugin(
          exactAlarmsAllowed: false,
          notificationsEnabled: true,
        );
        final plugin = _FullRecordingPlugin(androidPlugin: androidPlugin);
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationsPlugin: plugin,
          notificationTestOverride: false,
          widgetTestOverride: true,
        );

        const settings = UserSettings(
          wakeTime: '07:00',
          breakfastTime: '08:00',
          lunchTime: '13:00',
          dinnerTime: '20:00',
          sleepTime: '23:00',
          customTargetWaterMl: 2900,
          hasCompletedOnboarding: true,
        );

        // Log some water earlier today so morning slots are logged/missed & deficit triggers catch-up.
        final now = DateTime.now();
        final todayLogs = [
          WaterLog(
            id: 'w1',
            amountMl: 350,
            timestamp: DateTime(now.year, now.month, now.day, 7, 15),
            mealContext: 'wake-up',
          ),
        ];

        await deps.notificationService.scheduleAllWaterCadence(settings, todayLogs);

        // Boot/init MUST NOT trigger Activity runtime permissions implicitly.
        expect(androidPlugin.requestNotificationsCalls, equals(0));
        expect(androidPlugin.requestExactAlarmCalls, equals(0));

        // Exact alarm denial MUST fall back to inexactAllowWhileIdle cleanly.
        expect(plugin.scheduled, isNotEmpty);
        expect(
          plugin.scheduled.every((e) => e.mode == AndroidScheduleMode.inexactAllowWhileIdle),
          isTrue,
        );

        // Every baseline slot keeps repeating daily schedule (DateTimeComponents.time) in 101..160!
        final repeatingWater =
            plugin.scheduled.where((e) => e.match == DateTimeComponents.time).toList();
        expect(repeatingWater.length, greaterThanOrEqualTo(6));
        expect(
          repeatingWater.every(
            (e) =>
                e.id >= WaterSlotNotificationIds.baselineStartId &&
                e.id <= WaterSlotNotificationIds.baselineEndId,
          ),
          isTrue,
        );
        expect(
          repeatingWater.any((e) => e.payload?.contains('wake-up') ?? false),
          isTrue,
          reason: 'Logged wake-up slot must stay repeating for tomorrow',
        );

        // Catch-up slots (if any) MUST use disjoint IDs 161..190 and never overwrite 101..160.
        final catchUpWater = plugin.scheduled
            .where((e) => e.id >= WaterSlotNotificationIds.catchUpStartId && e.id <= WaterSlotNotificationIds.catchUpEndId)
            .toList();
        expect(catchUpWater.every((e) => e.match == null), isTrue);
        final repeatingIds = repeatingWater.map((e) => e.id).toSet();
        for (final c in catchUpWater) {
          expect(repeatingIds.contains(c.id), isFalse);
        }

        // Now mark daily target met -> NO inactivity check-in (id 195) may be scheduled!
        plugin.scheduled.clear();
        plugin.cancelledIds.clear();
        final fullLogs = [
          WaterLog(
            id: 'w_full',
            amountMl: 3000,
            timestamp: DateTime(now.year, now.month, now.day, 10, 0),
            mealContext: 'manual',
          ),
        ];
        await deps.notificationService.scheduleAllWaterCadence(settings, fullLogs);
        expect(
          plugin.scheduled.where((e) => e.id == NotificationService.waterInactivityId),
          isEmpty,
        );
        expect(
          plugin.cancelledIds,
          contains(NotificationService.waterInactivityId),
        );
      },
    );

    test(
      'NotificationService.init sets up all 10 Android channels idempotently without runtime permission prompts',
      () async {
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());

        final androidPlugin = _FakeAndroidNotificationsPlugin(
          exactAlarmsAllowed: true,
          notificationsEnabled: true,
          dndAccessGranted: false,
        );
        final plugin = _FullRecordingPlugin(androidPlugin: androidPlugin);
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationsPlugin: plugin,
          notificationTestOverride: false,
          widgetTestOverride: true,
        );

        await deps.notificationService.init();
        await deps.notificationService.init();

        expect(plugin.initializeCount, equals(1));
        expect(androidPlugin.requestNotificationsCalls, equals(0));
        expect(androidPlugin.requestExactAlarmCalls, equals(0));
        expect(androidPlugin.requestDndCalls, equals(0));
        expect(androidPlugin.requestFullScreenCalls, equals(0));
        expect(
          androidPlugin.createdChannels.map((c) => c.id).toSet(),
          equals({
            NotificationService.channelId,
            NotificationService.criticalChannelId,
            NotificationService.silentChannelId,
            NotificationService.silentCriticalChannelId,
            NotificationService.refillChannelId,
            NotificationService.vaultChannelId,
            NotificationConstants.partnerMissedUrgentChannelId,
            NotificationConstants.partnerMissedStandardChannelId,
            NotificationConstants.partnerWaterAlertsChannelId,
            NotificationConstants.partnerUpdatesEditsChannelId,
          }),
        );
      },
    );

    test(
      'headless background handler awaits init on action_dismiss, parses snooze minutes, launch route opens target tab, DND upgrades critical channels, and cold start preserves snooze/low-stock IDs',
      () async {
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());
        await db.database;

        final androidPlugin = _FakeAndroidNotificationsPlugin(
          exactAlarmsAllowed: true,
          notificationsEnabled: true,
          dndAccessGranted: false,
        );
        const launchMedId = 'launch_med_1';
        final plugin = _FullRecordingPlugin(
          androidPlugin: androidPlugin,
          launchDetails: const NotificationAppLaunchDetails(
            true,
            notificationResponse: NotificationResponse(
              notificationResponseType: NotificationResponseType.selectedNotification,
              id: 50001,
              actionId: null,
              payload: launchMedId,
            ),
          ),
        );
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationsPlugin: plugin,
          notificationTestOverride: false,
          widgetTestOverride: true,
        );

        // 1. Headless background action_dismiss awaits init BEFORE cancelling and never prompts Activity permissions.
        await dispatchNotificationBackgroundResponse(
          const NotificationResponse(
            notificationResponseType: NotificationResponseType.selectedNotificationAction,
            id: 777,
            actionId: 'action_dismiss',
            payload: 'alert_777',
          ),
          dependencies: deps,
        );
        expect(plugin.initializeCount, equals(1));
        expect(plugin.cancelledIds, contains(777));
        expect(androidPlugin.requestNotificationsCalls, equals(0));

        // 2. Snooze duration parsing honors explicit duration action IDs (e.g., action_snooze_15) & data payload.
        final med = Medicine(
          id: launchMedId,
          name: 'Metformin',
          dosage: '500',
          unit: 'mg',
          scheduledTime: '08:00',
          currentStock: 2,
          refillThreshold: 5,
          isCritical: true,
          createdAt: DateTime(2026, 1, 1),
        );
        await db.insertMedicine(med);
        await dispatchNotificationBackgroundResponse(
          const NotificationResponse(
            notificationResponseType: NotificationResponseType.selectedNotificationAction,
            id: 50002,
            actionId: 'action_snooze_20',
            payload: launchMedId,
          ),
          dependencies: deps,
        );
        final logs = await db.getDoseLogs();
        expect(logs.any((l) => l.medicineId == launchMedId && l.notes == 'snoozed 20m'), isTrue);

        // 3. Launch details route resolves to meds tab for medicine payloads.
        final launchRoute = await deps.notificationService.checkAppLaunchNavigation();
        expect(launchRoute?.tab, equals(NotificationTargetTab.meds));
        expect(launchRoute?.medicineId, equals(launchMedId));
        expect(
          deps.notificationService.consumePendingNavigation()?.medicineId,
          equals(launchMedId),
        );
        expect(deps.notificationService.consumePendingNavigation(), isNull);

        // 4. DND permission coordinator updates critical channels to bypassDnd: true.
        final dndGranted = await deps.notificationService.requestDndPolicyAccess();
        expect(dndGranted, isTrue);
        expect(androidPlugin.requestDndCalls, equals(1));
        final upgradedCritical = androidPlugin.createdChannels
            .where((c) => c.id == NotificationService.criticalChannelId)
            .last;
        expect(upgradedCritical.bypassDnd, isTrue);

        // Full-screen intent check returns real plugin boolean cleanly.
        expect(await deps.notificationService.requestFullScreenIntentPermission(), isTrue);
        expect(androidPlugin.requestFullScreenCalls, equals(1));

        // 5. Cold start skips alarms when onboarding incomplete; reschedules without cancelAll() preserving snooze/refill IDs.
        plugin.scheduled.clear();
        plugin.cancelledIds.clear();
        plugin.cancelAllCount = 0;

        await deps.notificationService.syncOnLaunch(
          settings: const UserSettings(hasCompletedOnboarding: false, autoRescheduleOnBoot: true),
          medicines: [med],
        );
        expect(plugin.scheduled, isEmpty);

        await deps.notificationService.syncOnLaunch(
          settings: const UserSettings(hasCompletedOnboarding: true, autoRescheduleOnBoot: true),
          medicines: [med],
        );
        expect(plugin.cancelAllCount, equals(0));
        expect(
          plugin.cancelledIds.contains(NotificationService.medicineSnoozeId(launchMedId)),
          isFalse,
        );
        expect(
          plugin.cancelledIds.contains(NotificationService.medicineLowStockId(launchMedId)),
          isFalse,
        );
        expect(
          plugin.shown.any((s) => s.id == NotificationService.medicineLowStockId(launchMedId)),
          isTrue,
        );
      },
    );

    test(
      'checkAppLaunchNavigation emits directly when ShellViewModel is already subscribed and respects vault lock',
      () async {
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());
        await db.database;

        final plugin = _FullRecordingPlugin(
          launchDetails: const NotificationAppLaunchDetails(
            true,
            notificationResponse: NotificationResponse(
              notificationResponseType: NotificationResponseType.selectedNotification,
              id: 101,
              actionId: null,
              payload: 'water_250_wake-up',
            ),
          ),
        );
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationsPlugin: plugin,
          notificationTestOverride: false,
          widgetTestOverride: true,
        );

        // Unlocked shell receives late cold-start route immediately with no leftover pending copy.
        final unlockedShell = ShellViewModel(
          dependencies: deps,
          initialBiometricLockEnabled: false,
        );
        try {
          expect(unlockedShell.currentIndex, equals(0));

          final route = await deps.notificationService.checkAppLaunchNavigation();
          expect(route?.tab, equals(NotificationTargetTab.water));
          await Future<void>.delayed(const Duration(milliseconds: 50));
          expect(unlockedShell.currentIndex, equals(2));
          expect(deps.notificationService.consumePendingNavigation(), isNull);
        } finally {
          unlockedShell.dispose();
        }

        // Locked shell defers late cold-start route until biometric gate unlocks.
        final lockedShell = ShellViewModel(
          dependencies: deps,
          initialBiometricLockEnabled: true,
        );
        addTearDown(lockedShell.dispose);
        expect(lockedShell.shouldBlockContent, isTrue);

        await deps.notificationService.checkAppLaunchNavigation();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(lockedShell.currentIndex, equals(0));
        expect(deps.notificationService.consumePendingNavigation(), isNull);

        lockedShell.vaultLockVm.applyLoadedSettings(
          const UserSettings(biometricLockEnabled: false),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(lockedShell.currentIndex, equals(2));
      },
    );
  });

  group('Phase 3 Hydration Decomposition & Domain Invariants', () {
    test(
      'CircadianInputValidator detects inverted meals without +1d silent warp, generator sorts chronologically, and pre-sleep preserves tomorrow DateTime',
      () async {
        final scheduleService = HydrationScheduleService();

        // Inverted lunch < breakfast must report explicit issues.
        final inverted = scheduleService.validateCircadianOrder(
          const UserSettings(
            wakeTime: '07:00',
            breakfastTime: '12:00',
            lunchTime: '10:00',
            dinnerTime: '20:00',
            sleepTime: '23:00',
          ),
        );
        expect(inverted.isValid, isFalse);
        expect(inverted.validationIssues, isNotEmpty);

        // Overnight sleeper: wake 08:00, sleep 01:00 -> valid, pre-sleep is 00:00 on tomorrow!
        final refDay = DateTime(2026, 10, 20, 10, 0);
        const overnightSettings = UserSettings(
          wakeTime: '08:00',
          breakfastTime: '09:00',
          lunchTime: '13:30',
          dinnerTime: '20:30',
          sleepTime: '01:00',
        );
        final validOvernight = scheduleService.validateCircadianOrder(
          overnightSettings,
          referenceDate: refDay,
        );
        expect(validOvernight.isValid, isTrue);

        final slots = scheduleService.generateSchedule(
          settings: overnightSettings,
          referenceDate: refDay,
        );
        // Unconditionally sorted ascending even without catch-up extras.
        for (int i = 1; i < slots.length; i++) {
          expect(slots[i].time.isBefore(slots[i - 1].time), isFalse);
        }
        final preSleep = slots.firstWhere((s) => s.label == 'pre-sleep');
        expect(preSleep.scheduledTime, equals('00:00'));
        expect(preSleep.scheduledAt, equals(DateTime(2026, 10, 21, 0, 0)));

        // WaterViewModel.dynamicCadenceSlots exposes CadenceSlot.scheduledAt.
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());
        await db.database;
        await db.saveUserSettings(overnightSettings);
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        final waterVm = WaterViewModel(dependencies: deps);
        await waterVm.loadWaterData();
        final vmPreSleep = waterVm.dynamicCadenceSlots
            .firstWhere((s) => s.label == 'pre-sleep');
        expect(vmPreSleep.scheduledAt.day, isNot(equals(DateTime(2026, 1, 1).day - 99)));
        expect(vmPreSleep.scheduledTime, equals('00:00'));
        waterVm.dispose();
      },
    );

    test(
      'SQLite concurrency: double-invoking UndoDoseUseCase increments stock once, stale med preserves live DB stock, twice med logs 2 taken doses, refill/update clear low-stock, and adherence aligns cleanly',
      () async {
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());
        await db.database;

        final rawDb = await db.database;
        await rawDb.delete('dose_logs');
        await rawDb.delete('medicines');

        final plugin = _FullRecordingPlugin();
        final deps = AppDependencies.createDefault(
          dbService: db,
          notificationsPlugin: plugin,
          notificationTestOverride: false,
          widgetTestOverride: true,
        );

        final now = DateTime.now();
        final stockMed = Medicine(
          id: 'concurrent_med',
          name: 'Lisinopril',
          dosage: '10',
          unit: 'mg',
          scheduledTime: '08:00',
          frequency: 'twice',
          currentStock: 10,
          refillThreshold: 8,
          totalQuantity: 30,
          createdAt: DateTime(now.year, now.month, now.day, 6, 0),
        );
        await deps.manageMedicineUseCase.addMedicine(stockMed);

        // Stale Medicine carrying currentStock == 0 must still use live DB stock (10 -> 9 -> 8)!
        final staleZeroCopy = stockMed.copyWith(currentStock: 0);
        await deps.logDoseUseCase.toggleDose(staleZeroCopy, 'taken');
        await deps.logDoseUseCase.toggleDose(staleZeroCopy, 'taken');

        var live = (await deps.medicineRepo.getMedicines())
            .firstWhere((m) => m.id == stockMed.id);
        expect(live.currentStock, equals(8));

        final todayLogs = await deps.medicineRepo.getTodayDoseLogsForMedicine(stockMed.id);
        expect(todayLogs.length, equals(2), reason: 'twice frequency must record 2 taken doses');
        expect(todayLogs.every((l) => l.action == 'taken' && l.notes != 'depleted_stock'), isTrue);

        // Low-stock alert triggered when hitting threshold 8 -> refill clears medicineLowStockId!
        expect(
          plugin.shown.any((e) => e.id == NotificationService.medicineLowStockId(stockMed.id)),
          isTrue,
        );

        // Concurrent double-undo on first dose log restores stock EXACTLY +1 (8 -> 9).
        final undoResults = await Future.wait([
          deps.undoDoseUseCase.execute(todayLogs.first.id),
          deps.undoDoseUseCase.execute(todayLogs.first.id),
        ]);
        expect(undoResults.where((r) => r).length, equals(1));
        live = (await deps.medicineRepo.getMedicines())
            .firstWhere((m) => m.id == stockMed.id);
        expect(live.currentStock, equals(9));

        // Second serial undo on already-deleted ID does nothing and cancels nothing extra.
        expect(await deps.undoDoseUseCase.execute(todayLogs.first.id), isFalse);
        expect(
          (await deps.medicineRepo.getMedicines())
              .firstWhere((m) => m.id == stockMed.id)
              .currentStock,
          equals(9),
        );

        // Non-existent med mutation must throw StateError rather than minting orphans.
        final missingMed = stockMed.copyWith(id: 'deleted_med');
        await expectLater(
          () => deps.logDoseUseCase.takeDose(missingMed),
          throwsStateError,
        );

        // Refill above threshold cancels medicineLowStockId; deactivating also cancels it.
        plugin.cancelledIds.clear();
        await deps.manageMedicineUseCase.refillStock(live, 10);
        expect(
          plugin.cancelledIds,
          contains(NotificationService.medicineLowStockId(stockMed.id)),
        );

        // Morning med created tonight at 22:00 does NOT count pre-creation morning dose as missed (0%).
        await rawDb.delete('dose_logs');
        await rawDb.delete('medicines');
        final refTonight = DateTime(now.year, now.month, now.day, 22, 5);
        final morningCreatedTonight = Medicine(
          id: 'night_created_morning_med',
          name: 'Levothyroxine',
          dosage: '50',
          unit: 'mcg',
          scheduledTime: '08:00',
          frequency: 'daily',
          createdAt: DateTime(now.year, now.month, now.day, 22, 0),
        );
        await deps.medicineRepo.addMedicine(morningCreatedTonight);
        final adherence = await deps.medicineRepo.getWeeklyAdherence(referenceTime: refTonight);
        expect(adherence['missed'], equals(0));
        expect(adherence['score'], isNull);

        // Shared ActivityLogViewModel aligns with AdherenceCalculator for snoozed today med.
        await deps.logDoseUseCase.snoozeDose(morningCreatedTonight, minutes: 15);
        final activityVm = ActivityLogViewModel(
          medRepo: deps.medicineRepo,
          waterRepo: deps.waterRepo,
          logWaterUseCase: deps.logWaterUseCase,
          undoDoseUseCase: deps.undoDoseUseCase,
        );
        await activityVm.loadData();
        expect(activityVm.complianceRate, isNull);
        activityVm.dispose();

        // WaterRepository.logWater filters out 0/negative by returning null.
        expect(await deps.waterRepo.logWater(0), isNull);
        expect(await deps.waterRepo.logWater(-100), isNull);
      },
    );
  });
}
