import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/domain/models/dose_log.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'helpers/test_dependencies.dart';

class _RecordingNotificationsPlugin extends Fake
    implements FlutterLocalNotificationsPlugin {
  final List<({int id, String? title, String? body, String? payload})> shown = [];
  final List<
      ({
        int id,
        String? title,
        String? body,
        String? payload,
        tz.TZDateTime scheduledDate,
        NotificationDetails notificationDetails,
        DateTimeComponents? match,
      })> scheduled = [];
  final List<int> cancelledIds = [];
  int cancelAllCount = 0;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback? onDidReceiveBackgroundNotificationResponse,
  }) async =>
      true;

  @override
  T? resolvePlatformSpecificImplementation<
          T extends FlutterLocalNotificationsPlatform>() =>
      null;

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
      payload: payload,
      scheduledDate: scheduledDate,
      notificationDetails: notificationDetails,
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
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Notification Delivery & Expandable Content Tests', () {
    test('Medicine model retains instructions and serializes correctly', () {
      final med = Medicine(
        id: 'med-test-1',
        name: 'Metformin',
        dosage: '500',
        unit: 'mg',
        scheduledTime: '09:00',
        foodTiming: 'with meal',
        isCritical: true,
        instructions: 'take with plenty of water',
        createdAt: DateTime.now(),
      );

      expect(med.instructions, equals('take with plenty of water'));
      final map = med.toMap();
      expect(map['instructions'], equals('take with plenty of water'));

      final reconstructed = Medicine.fromMap(map);
      expect(reconstructed.instructions, equals('take with plenty of water'));
      expect(reconstructed.isCritical, isTrue);
    });

    test('Immediate alert, vault alert, and low stock warnings invoke plugin with exact IDs & bodies',
        () async {
      final plugin = _RecordingNotificationsPlugin();
      final deps = createScopedTestDependencies(
        notificationsPlugin: plugin,
        notificationTestOverride: false,
      );
      addTearDown(() => disposeScopedTestDependencies(deps));
      await deps.dbService.database;
      final service = deps.notificationService;

      await service.showImmediateAlert(
        id: 1001,
        title: 'critical emergency reminder',
        body: 'heart rate stabilizer dose overdue',
        isCritical: true,
        soundEnabled: true,
      );
      await service.showVaultNotification(
        title: 'cryptographic vault backup exported',
        body: 'sha-256 integrity verified successfully',
      );

      final lowMed = Medicine(
        id: 'low-stock-med',
        name: 'Atorvastatin',
        dosage: '20',
        scheduledTime: '21:00',
        currentStock: 3,
        refillThreshold: 7,
        instructions: 'take before bed',
        createdAt: DateTime.now(),
      );
      final pausedLowMed = Medicine(
        id: 'paused-low-stock',
        name: 'Aspirin',
        dosage: '75',
        scheduledTime: '08:00',
        currentStock: 1,
        refillThreshold: 7,
        isActive: false,
        createdAt: DateTime.now(),
      );
      await service.checkAndNotifyLowStock([lowMed, pausedLowMed]);

      expect(plugin.shown.length, equals(3));
      expect(plugin.shown[0].id, equals(1001));
      expect(plugin.shown[0].payload, equals('alert_1001'));
      expect(plugin.shown[1].id, equals(9991));
      expect(plugin.shown[1].payload, equals('vault_9991'));
      expect(plugin.shown[2].id, equals(NotificationService.medicineLowStockId('low-stock-med')));
      expect(plugin.shown[2].title, contains('atorvastatin'));
      expect(plugin.shown[2].body, contains('3 left'));
    });

    test('Medicine reminder weekday recurrence, PRN skipping, and water cadence scheduling behave accurately',
        () async {
      final plugin = _RecordingNotificationsPlugin();
      final deps = createScopedTestDependencies(
        notificationsPlugin: plugin,
        notificationTestOverride: false,
      );
      addTearDown(() => disposeScopedTestDependencies(deps));
      await deps.dbService.database;
      final service = deps.notificationService;

      final dailyMed = Medicine(
        id: 'med-daily',
        name: 'Lisinopril',
        dosage: '10',
        unit: 'mg',
        scheduledTime: '08:00',
        foodTiming: 'before food',
        frequency: 'daily',
        instructions: 'monitor blood pressure regularly',
        createdAt: DateTime.now(),
      );
      await service.scheduleMedicineReminder(dailyMed, soundEnabled: true);
      final dailyReminderId = NotificationService.medicineReminderId('med-daily', weekdayOffset: 0);
      final dailyReminder = plugin.scheduled.singleWhere((e) => e.id == dailyReminderId);
      final allowedDailyIds = {
        dailyReminderId,
        NotificationService.medicineFollowUpId('med-daily', attempt: 1),
        NotificationService.medicineFollowUpId('med-daily', attempt: 2),
      };
      expect(
        plugin.scheduled.every((e) => allowedDailyIds.contains(e.id)),
        isTrue,
      );
      expect(dailyReminder.match, equals(DateTimeComponents.time));
      expect(dailyReminder.body, contains('monitor blood pressure regularly'));
      expect(dailyReminder.notificationDetails.android!.ongoing, isTrue);
      expect(dailyReminder.notificationDetails.android!.autoCancel, isFalse);
      expect(
        dailyReminder.notificationDetails.android!.category,
        equals(AndroidNotificationCategory.reminder),
      );
      expect(
        dailyReminder.notificationDetails.android!.audioAttributesUsage,
        equals(AudioAttributesUsage.notification),
      );

      plugin.scheduled.clear();
      plugin.cancelledIds.clear();

      final weekdayMed = Medicine(
        id: 'med-weekdays',
        name: 'Methotrexate',
        dosage: '10',
        unit: 'mg',
        scheduledTime: '09:00',
        frequency: 'mon, wed',
        createdAt: DateTime.now(),
      );
      await service.scheduleMedicineReminder(weekdayMed, soundEnabled: false);
      final expectedWeekdayIds = {
        NotificationService.medicineReminderId('med-weekdays', weekdayOffset: DateTime.monday),
        NotificationService.medicineReminderId('med-weekdays', weekdayOffset: DateTime.wednesday),
      };
      final recurringWeekdays =
          plugin.scheduled.where((e) => expectedWeekdayIds.contains(e.id)).toList();
      expect(recurringWeekdays.map((e) => e.id).toSet(), equals(expectedWeekdayIds));
      expect(
        recurringWeekdays.every((e) => e.match == DateTimeComponents.dayOfWeekAndTime),
        isTrue,
      );
      expect(
        recurringWeekdays.every(
          (e) =>
              e.notificationDetails.android!.ongoing == true &&
              e.notificationDetails.android!.autoCancel == false,
        ),
        isTrue,
      );

      plugin.scheduled.clear();
      plugin.cancelledIds.clear();

      final prnMed = Medicine(
        id: 'med-prn',
        name: 'Ibuprofen',
        dosage: '400',
        unit: 'mg',
        scheduledTime: '08:00',
        frequency: 'as needed',
        createdAt: DateTime.now(),
      );
      await service.scheduleMedicineReminder(prnMed, soundEnabled: true);
      expect(plugin.scheduled, isEmpty);
      expect(plugin.cancelledIds, contains(NotificationService.medicineReminderId('med-prn', weekdayOffset: 0)));

      plugin.scheduled.clear();
      plugin.cancelledIds.clear();
      await service.scheduleSnoozeAlert(dailyMed, minutes: 15, soundEnabled: true);
      expect(
        plugin.scheduled.single.id,
        equals(NotificationService.medicineSnoozeId('med-daily')),
      );
      expect(plugin.scheduled.single.notificationDetails.android!.ongoing, isTrue);
      expect(plugin.scheduled.single.notificationDetails.android!.autoCancel, isFalse);
      expect(
        plugin.cancelledIds,
        containsAll([
          NotificationService.medicineFollowUpId('med-daily', attempt: 1),
          NotificationService.medicineFollowUpId('med-daily', attempt: 2),
        ]),
      );

      plugin.scheduled.clear();
      plugin.cancelledIds.clear();
      const settings = UserSettings(
        wakeTime: '06:30',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        sleepTime: '22:30',
        pauseAfterMealMinutes: 45,
      );
      await service.scheduleAllWaterCadence(settings);
      expect(plugin.cancelledIds, containsAllInOrder([101, 160]));
      expect(plugin.scheduled, isNotEmpty);

      await service.cancelAll();
      expect(plugin.cancelAllCount, equals(1));
    });

    test('Follow-up reminders schedule +15m and +30m when due and cancel once handled', () async {
      final plugin = _RecordingNotificationsPlugin();
      final deps = createScopedTestDependencies(
        notificationsPlugin: plugin,
        notificationTestOverride: false,
      );
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('dose_logs');
      await db.delete('medicines');

      final service = deps.notificationService;
      final med = Medicine(
        id: 'med-followup',
        name: 'Metformin',
        dosage: '500',
        unit: 'mg',
        scheduledTime: '08:00',
        foodTiming: 'after breakfast',
        frequency: 'daily',
        createdAt: DateTime(2026, 12, 27, 7, 0),
      );
      await deps.dbService.insertMedicine(med);

      final beforeDue = tz.TZDateTime(tz.local, 2026, 12, 27, 7, 50);
      await service.scheduleFollowUpReminders(
        med,
        soundEnabled: true,
        referenceNow: beforeDue,
      );
      expect(plugin.scheduled.length, equals(2));
      expect(
        plugin.scheduled[0].id,
        equals(NotificationService.medicineFollowUpId('med-followup', attempt: 1)),
      );
      expect(
        plugin.scheduled[0].scheduledDate,
        equals(tz.TZDateTime(tz.local, 2026, 12, 27, 8, 15)),
      );
      expect(
        plugin.scheduled[1].id,
        equals(NotificationService.medicineFollowUpId('med-followup', attempt: 2)),
      );
      expect(
        plugin.scheduled[1].scheduledDate,
        equals(tz.TZDateTime(tz.local, 2026, 12, 27, 8, 30)),
      );
      expect(
        plugin.scheduled.every(
          (e) =>
              e.notificationDetails.android!.ongoing == true &&
              e.notificationDetails.android!.autoCancel == false &&
              e.notificationDetails.android!.category == AndroidNotificationCategory.reminder &&
              e.notificationDetails.android!.audioAttributesUsage ==
                  AudioAttributesUsage.notification,
        ),
        isTrue,
      );

      // Only the +30m follow-up remains when it is 08:20.
      plugin.scheduled.clear();
      final betweenFollowUps = tz.TZDateTime(tz.local, 2026, 12, 27, 8, 20);
      await service.scheduleFollowUpReminders(
        med,
        soundEnabled: true,
        referenceNow: betweenFollowUps,
      );
      expect(
        plugin.scheduled.map((e) => e.id).toList(),
        equals([NotificationService.medicineFollowUpId('med-followup', attempt: 2)]),
      );

      // Handled doses (taken, skip, or snooze) skip follow-ups.
      for (final action in ['taken', 'skip', 'snooze']) {
        await db.delete('dose_logs');
        await deps.dbService.insertDoseWithStockTransaction(
          DoseLog(
            id: 'log-$action',
            medicineId: med.id,
            medicineName: med.name,
            dosage: med.dosage,
            unit: med.unit,
            action: action,
            timestamp: beforeDue,
          ),
        );
        plugin.scheduled.clear();
        await service.scheduleFollowUpReminders(
          med,
          soundEnabled: true,
          referenceNow: beforeDue,
        );
        expect(plugin.scheduled, isEmpty);
      }

      // Cancelling snooze also clears both follow-up alerts.
      plugin.cancelledIds.clear();
      await service.cancelSnoozeAlert(med.id);
      expect(
        plugin.cancelledIds,
        containsAll([
          NotificationService.medicineSnoozeId(med.id),
          NotificationService.medicineFollowUpId(med.id, attempt: 1),
          NotificationService.medicineFollowUpId(med.id, attempt: 2),
        ]),
      );
    });

    test('Medicine reminders stay ongoing on reminder channel while water and general alerts stay swipeable', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final notifService = deps.notificationService;

      // 1. Standard medicine reminder uses ongoing + autoCancel:false on reminder channel
      final medDetails = notifService.createAlarmNotificationDetails(
        title: 'aspirin',
        body: '100mg · after food',
        isMedicine: true,
        ongoing: true,
        autoCancel: false,
      );
      final medAndroid = medDetails.android!;
      expect(medAndroid.ongoing, isTrue);
      expect(medAndroid.autoCancel, isFalse);
      expect(medAndroid.category, equals(AndroidNotificationCategory.reminder));
      expect(medAndroid.audioAttributesUsage, equals(AudioAttributesUsage.notification));
      expect(medAndroid.actions!.length, equals(3));
      expect(medAndroid.actions!.every((dynamic a) => a.cancelNotification == true), isTrue);
      final medActionIds = medAndroid.actions!.map((dynamic a) => a.id).toList();
      expect(medActionIds, containsAll(<String>['action_take', 'action_snooze', 'action_skip']));
      expect(medDetails.iOS?.categoryIdentifier, equals('med_reminder_category'));

      // 2. Critical medicine alarm stays ongoing on alarm channel
      final critDetails = notifService.createAlarmNotificationDetails(
        title: 'urgent · insulin',
        body: '10 units',
        isCritical: true,
        isMedicine: true,
        ongoing: true,
        autoCancel: false,
      );
      expect(critDetails.android!.ongoing, isTrue);
      expect(critDetails.android!.autoCancel, isFalse);
      expect(critDetails.android!.category, equals(AndroidNotificationCategory.alarm));
      expect(critDetails.android!.audioAttributesUsage, equals(AudioAttributesUsage.alarm));

      // 3. Water reminder is calm & swipeable with drink + later actions
      final waterDetails = notifService.createAlarmNotificationDetails(
        title: 'water time',
        body: '250 ml · morning',
        isWater: true,
        waterMl: 250,
      );
      final waterAndroid = waterDetails.android!;
      expect(waterAndroid.ongoing, isFalse);
      expect(waterAndroid.autoCancel, isTrue);
      expect(waterAndroid.actions!.length, equals(2));
      expect(waterAndroid.actions!.every((dynamic a) => a.cancelNotification == true), isTrue);
      final waterActionIds = waterAndroid.actions!.map((dynamic a) => a.id).toList();
      expect(waterActionIds, containsAll(<String>['action_drink_water', 'action_snooze_water']));
      expect(waterDetails.iOS?.categoryIdentifier, equals('water_reminder_category'));

      // 4. General alert is calm & swipeable
      final alertDetails = notifService.createAlarmNotificationDetails(
        title: 'reminder',
        body: 'test alert',
      );
      final alertAndroid = alertDetails.android!;
      expect(alertAndroid.ongoing, isFalse);
      expect(alertAndroid.autoCancel, isTrue);
      expect(alertAndroid.actions!.length, equals(1));
      expect(alertAndroid.actions!.first.id, equals('action_dismiss'));
      expect(alertAndroid.actions!.first.cancelNotification, isTrue);
      expect(alertDetails.iOS?.categoryIdentifier, equals('general_alarm_category'));
    });

    test('processNotificationResponse ignores body taps and requires explicit actions', () async {
      final plugin = _RecordingNotificationsPlugin();
      final deps = createScopedTestDependencies(
        notificationsPlugin: plugin,
        notificationTestOverride: false,
      );
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      await db.delete('dose_logs');
      await db.delete('medicines');
      await db.delete('water_logs');

      final service = deps.notificationService;

      // Body tap (actionId == null) must leave notification and DB state untouched
      const bodyTapResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 777,
        actionId: null,
        payload: 'water_250_cadence',
      );
      await service.processNotificationResponse(bodyTapResponse);
      expect(plugin.cancelledIds, isEmpty);
      expect(await deps.dbService.getWaterLogsForDate(DateTime.now()), isEmpty);

      // Dismiss action cancels exact notification ID
      const dismissResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotificationAction,
        id: 888,
        actionId: 'action_dismiss',
        payload: 'alert_888',
      );
      await service.processNotificationResponse(dismissResponse);
      expect(plugin.cancelledIds, equals([888]));

      // Action take logs a dose in SQLite
      await deps.dbService.insertMedicine(
        Medicine(
          id: 'action-med-1',
          name: 'Metformin',
          dosage: '500',
          scheduledTime: '08:00',
          currentStock: 10,
          createdAt: DateTime.now(),
        ),
      );
      const takeResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotificationAction,
        id: 50001,
        actionId: 'action_take',
        payload: 'action-med-1',
      );
      await service.processNotificationResponse(takeResponse);
      final logs = (await deps.dbService.getDoseLogs())
          .where((l) => l.medicineId == 'action-med-1')
          .toList();
      expect(logs.length, equals(1));
      expect(logs.single.action, equals('taken'));
    });

    test('Deterministic FNV-1a notification IDs stay non-overlapping and sound/html flags honor config', () {
      final rem0 = NotificationService.medicineReminderId('med-alpha', weekdayOffset: 0);
      final rem1 = NotificationService.medicineReminderId('med-alpha', weekdayOffset: 1);
      final snooze = NotificationService.medicineSnoozeId('med-alpha');
      final followUp1 = NotificationService.medicineFollowUpId('med-alpha', attempt: 1);
      final followUp2 = NotificationService.medicineFollowUpId('med-alpha', attempt: 2);
      final stock = NotificationService.medicineLowStockId('med-alpha');

      expect(rem0, equals(NotificationService.medicineReminderId('med-alpha', weekdayOffset: 0)));
      expect({rem0, rem1, snooze, followUp1, followUp2, stock}.length, equals(6));
      for (final id in [rem0, rem1, snooze, followUp1, followUp2, stock]) {
        expect(id, greaterThan(10000));
        expect(id, lessThan(0x7FFFFFFF));
      }

      final detailsDeps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(detailsDeps));
      final silentDetails = detailsDeps.notificationService.createAlarmNotificationDetails(
        title: 'Metformin & Co <500mg>',
        body: 'Dose with water & food <daily>',
        isMedicine: true,
        soundEnabled: false,
      );
      expect(silentDetails.android!.channelId, equals(NotificationService.silentChannelId));
      expect(silentDetails.android!.playSound, isFalse);
      expect(silentDetails.iOS!.presentSound, isFalse);
      final style = silentDetails.android!.styleInformation as BigTextStyleInformation;
      expect(style.htmlFormatBigText, isFalse);
      expect(style.htmlFormatContentTitle, isFalse);

      final loudCritical = detailsDeps.notificationService.createAlarmNotificationDetails(
        title: 'Critical',
        body: 'Now',
        isCritical: true,
        isMedicine: true,
        soundEnabled: true,
      );
      expect(loudCritical.android!.channelId, equals(NotificationService.criticalChannelId));
      expect(loudCritical.android!.playSound, isTrue);
      expect(loudCritical.iOS!.presentSound, isTrue);
    });
  });
}
