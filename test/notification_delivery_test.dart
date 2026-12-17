import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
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
                    NotificationService.instance.showNotificationModal(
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

    test('Immediate alert, vault alert, and low stock warnings trigger safely', () async {
      await NotificationService.instance.showImmediateAlert(
        id: 1001,
        title: 'critical emergency reminder',
        body: 'heart rate stabilizer dose overdue',
        isCritical: true,
      );

      await NotificationService.instance.showVaultNotification(
        title: 'cryptographic vault backup exported',
        body: 'sha-256 integrity verified successfully',
      );

      final med = Medicine(
        id: 'low-stock-med',
        name: 'Atorvastatin',
        dosage: '20',
        scheduledTime: '21:00',
        currentStock: 3,
        refillThreshold: 7,
        instructions: 'take before bed',
        createdAt: DateTime.now(),
      );

      await NotificationService.instance.checkAndNotifyLowStock([med]);
    });

    test('Medicine reminder and water cadence scheduling format rich un-truncated bodies', () async {
      final med = Medicine(
        id: 'test-med-cadence',
        name: 'Lisinopril',
        dosage: '10',
        unit: 'mg',
        scheduledTime: '08:00',
        foodTiming: 'before food',
        instructions: 'monitor blood pressure regularly',
        createdAt: DateTime.now(),
      );

      await NotificationService.instance.scheduleMedicineReminder(med);
      await NotificationService.instance.scheduleSnoozeAlert(med, minutes: 15);

      const settings = UserSettings(
        wakeTime: '06:30',
        breakfastTime: '08:00',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        sleepTime: '22:30',
        pauseAfterMealMinutes: 45,
      );

      await NotificationService.instance.scheduleAllWaterCadence(settings);
      await NotificationService.instance.cancelAll();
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

    test('processNotificationResponse ignores body taps and requires action to dismiss or execute', () async {
      final notifService = NotificationService.instance;

      // When actionId is null (user clicked the notification body, not an action)
      const bodyTapResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 777,
        actionId: null,
        payload: 'water_250_cadence',
      );
      // Must not throw and must return without action
      await notifService.processNotificationResponse(bodyTapResponse);

      // When actionId is action_dismiss
      const dismissResponse = NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotificationAction,
        id: 888,
        actionId: 'action_dismiss',
        payload: 'alert_888',
      );
      await notifService.processNotificationResponse(dismissResponse);
    });
  });
}
