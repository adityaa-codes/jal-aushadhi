import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/core/widgets/notification_detail_modal.dart';

class _RecordingNotificationsPlugin extends Fake
    implements FlutterLocalNotificationsPlugin {
  final List<({int id, String? title, String? body, String? payload})> shown = [];
  final List<({int id, String? title, String? body, String? payload, DateTimeComponents? match})>
      scheduled = [];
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
    testWidgets('showNotificationModal displays full un-truncated message, category, and timestamp',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    NotificationDetailModal.show(
                      context,
                      title: 'time for amoxicillin',
                      body:
                          '500mg · after food · take with a full glass of water, do not crush tablet, complete entire prescribed 7-day antibiotic course even if feeling better',
                      time: '08:30 AM',
                      category: 'critical medication alarm',
                    );
                  },
                  child: const Text('open notification'),
                );
              },
            ),
          ),
        ),
      );

      // Tap button to open modal
      await tester.tap(find.text('open notification'));
      await tester.pumpAndSettle();

      // Verify category pill
      expect(find.text('CRITICAL MEDICATION ALARM'), findsOneWidget);

      // Verify timestamp
      expect(find.text('08:30 AM'), findsOneWidget);

      // Verify full title
      expect(find.text('time for amoxicillin'), findsOneWidget);

      // Verify complete un-truncated body text
      expect(
        find.text(
          '500mg · after food · take with a full glass of water, do not crush tablet, complete entire prescribed 7-day antibiotic course even if feeling better',
        ),
        findsOneWidget,
      );

      // Verify dismiss button works
      expect(find.text('dismiss'), findsOneWidget);
      await tester.tap(find.text('dismiss'));
      await tester.pumpAndSettle();

      expect(find.text('dismiss'), findsNothing);
    });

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
      LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
      await LocalDbService.instance.database;
      final service = NotificationService(plugin: plugin, isTestOverride: false);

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
      expect(plugin.shown[2].title, contains('Atorvastatin'));
      expect(plugin.shown[2].body, contains('only 3 left'));
    });

    test('Medicine reminder weekday recurrence, PRN skipping, and water cadence scheduling behave accurately',
        () async {
      final plugin = _RecordingNotificationsPlugin();
      LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
      await LocalDbService.instance.database;
      final service = NotificationService(plugin: plugin, isTestOverride: false);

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
      expect(
        plugin.scheduled.map((e) => e.id).toList(),
        equals([NotificationService.medicineReminderId('med-daily', weekdayOffset: 0)]),
      );
      expect(plugin.scheduled.single.match, equals(DateTimeComponents.time));
      expect(plugin.scheduled.single.body, contains('monitor blood pressure regularly'));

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
      expect(
        plugin.scheduled.map((e) => e.id).toSet(),
        equals({
          NotificationService.medicineReminderId('med-weekdays', weekdayOffset: DateTime.monday),
          NotificationService.medicineReminderId('med-weekdays', weekdayOffset: DateTime.wednesday),
        }),
      );
      expect(
        plugin.scheduled.every((e) => e.match == DateTimeComponents.dayOfWeekAndTime),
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
      await service.scheduleSnoozeAlert(dailyMed, minutes: 15, soundEnabled: true);
      expect(
        plugin.scheduled.single.id,
        equals(NotificationService.medicineSnoozeId('med-daily')),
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

    test('Notification configurations are non-dismissable (ongoing: true, autoCancel: false) and require actions', () {
      final notifService = NotificationService.instance;

      // 1. Medicine Alarm Notification Details
      final medDetails = notifService.createAlarmNotificationDetails(
        title: 'time for aspirin',
        body: '100mg · after food',
        isMedicine: true,
      );
      final medAndroid = medDetails.android!;
      expect(medAndroid.ongoing, isTrue, reason: 'Medicine notification must be ongoing (non-dismissable)');
      expect(medAndroid.autoCancel, isFalse, reason: 'Tapping medicine notification body must not dismiss it');
      expect(medAndroid.actions, isNotNull);
      expect(medAndroid.actions!.length, equals(3));
      expect(medAndroid.actions!.every((a) => a.cancelNotification == true), isTrue);
      final medActionIds = medAndroid.actions!.map((a) => a.id).toList();
      expect(medActionIds, containsAll(<String>['action_take', 'action_snooze', 'action_skip']));
      expect(medDetails.iOS?.categoryIdentifier, equals('med_reminder_category'));

      // 2. Water Reminder Notification Details
      final waterDetails = notifService.createAlarmNotificationDetails(
        title: 'water reminder',
        body: '250 ml · morning',
        isWater: true,
        waterMl: 250,
      );
      final waterAndroid = waterDetails.android!;
      expect(waterAndroid.ongoing, isTrue, reason: 'Water notification must be ongoing (non-dismissable)');
      expect(waterAndroid.autoCancel, isFalse, reason: 'Tapping water notification body must not dismiss it');
      expect(waterAndroid.actions, isNotNull);
      expect(waterAndroid.actions!.length, equals(2));
      expect(waterAndroid.actions!.every((a) => a.cancelNotification == true), isTrue);
      final waterActionIds = waterAndroid.actions!.map((a) => a.id).toList();
      expect(waterActionIds, containsAll(<String>['action_drink_water', 'action_snooze_water']));
      expect(waterDetails.iOS?.categoryIdentifier, equals('water_reminder_category'));

      // 3. General Alert / Test Alert Notification Details
      final alertDetails = notifService.createAlarmNotificationDetails(
        title: 'immediate alarm',
        body: 'test alert',
      );
      final alertAndroid = alertDetails.android!;
      expect(alertAndroid.ongoing, isTrue, reason: 'General alert notification must be ongoing (non-dismissable)');
      expect(alertAndroid.autoCancel, isFalse, reason: 'Tapping alert notification body must not dismiss it');
      expect(alertAndroid.actions, isNotNull);
      expect(alertAndroid.actions!.length, equals(1));
      expect(alertAndroid.actions!.first.id, equals('action_dismiss'));
      expect(alertAndroid.actions!.first.cancelNotification, isTrue);
      expect(alertDetails.iOS?.categoryIdentifier, equals('general_alarm_category'));
    });

    test('processNotificationResponse ignores body taps and requires explicit actions', () async {
      final plugin = _RecordingNotificationsPlugin();
      LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
      final db = await LocalDbService.instance.database;
      await db.delete('dose_logs');
      await db.delete('medicines');
      await db.delete('water_logs');

      final service = NotificationService(plugin: plugin, isTestOverride: false);

      // Body tap (actionId == null) must leave notification and DB state untouched
      const bodyTapResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 777,
        actionId: null,
        payload: 'water_250_cadence',
      );
      await service.processNotificationResponse(bodyTapResponse);
      expect(plugin.cancelledIds, isEmpty);
      expect(await LocalDbService.instance.getWaterLogsForDate(DateTime.now()), isEmpty);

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
      await LocalDbService.instance.insertMedicine(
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
      final logs = (await LocalDbService.instance.getDoseLogs())
          .where((l) => l.medicineId == 'action-med-1')
          .toList();
      expect(logs.length, equals(1));
      expect(logs.single.action, equals('taken'));
    });

    test('Deterministic FNV-1a notification IDs stay non-overlapping and sound/html flags honor config', () {
      final rem0 = NotificationService.medicineReminderId('med-alpha', weekdayOffset: 0);
      final rem1 = NotificationService.medicineReminderId('med-alpha', weekdayOffset: 1);
      final snooze = NotificationService.medicineSnoozeId('med-alpha');
      final stock = NotificationService.medicineLowStockId('med-alpha');

      expect(rem0, equals(NotificationService.medicineReminderId('med-alpha', weekdayOffset: 0)));
      expect({rem0, rem1, snooze, stock}.length, equals(4));
      for (final id in [rem0, rem1, snooze, stock]) {
        expect(id, greaterThan(10000));
        expect(id, lessThan(0x7FFFFFFF));
      }

      final silentDetails = NotificationService.instance.createAlarmNotificationDetails(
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

      final loudCritical = NotificationService.instance.createAlarmNotificationDetails(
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
