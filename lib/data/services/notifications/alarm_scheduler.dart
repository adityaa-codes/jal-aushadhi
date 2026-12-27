import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../domain/models/clock_time.dart';
import '../../../domain/models/medicine.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/models/water_log.dart';
import '../../../domain/utils/calendar_date.dart';
import '../hydration_schedule_service.dart';
import '../local_db_service.dart';
import '../vibration_service.dart';
import 'notification_bootstrap.dart';
import 'notification_permission_coordinator.dart';

/// Schedules and cancels medication alarms, water cadence slots, snoozes, and refill alerts.
class AlarmScheduler {
  final FlutterLocalNotificationsPlugin _plugin;
  final LocalDbService _db;
  final HydrationScheduleService _schedule;
  final VibrationService _vibration;
  final NotificationBootstrap _bootstrap;
  final NotificationPermissionCoordinator _permissions;

  Future<void> _waterSerialization = Future<void>.value();

  AlarmScheduler({
    required FlutterLocalNotificationsPlugin plugin,
    required LocalDbService dbService,
    required HydrationScheduleService scheduleService,
    required VibrationService vibrationService,
    required NotificationBootstrap bootstrap,
    required NotificationPermissionCoordinator permissions,
  })  : _plugin = plugin,
        _db = dbService,
        _schedule = scheduleService,
        _vibration = vibrationService,
        _bootstrap = bootstrap,
        _permissions = permissions;

  /// Builds cross-platform notification details configured with calm actions and channel sound settings.
  NotificationDetails createAlarmNotificationDetails({
    required String title,
    required String body,
    bool isCritical = false,
    bool isMedicine = false,
    bool isWater = false,
    bool soundEnabled = true,
    bool ongoing = false,
    bool fullScreenIntent = false,
    bool autoCancel = true,
    int? waterMl,
    StyleInformation? styleInformation,
  }) {
    final activeChannel = isCritical
        ? (soundEnabled
            ? NotificationConstants.criticalChannelId
            : NotificationConstants.silentCriticalChannelId)
        : (soundEnabled
            ? NotificationConstants.channelId
            : NotificationConstants.silentChannelId);
    final activeChannelName = isCritical
        ? (soundEnabled
            ? NotificationConstants.criticalChannelName
            : NotificationConstants.silentCriticalChannelName)
        : (soundEnabled
            ? NotificationConstants.channelName
            : NotificationConstants.silentChannelName);
    final activeDesc = isCritical
        ? (soundEnabled
            ? NotificationConstants.criticalChannelDesc
            : NotificationConstants.silentCriticalChannelDesc)
        : (soundEnabled
            ? NotificationConstants.channelDesc
            : NotificationConstants.silentChannelDesc);

    final actions = isMedicine
        ? const <AndroidNotificationAction>[
            AndroidNotificationAction(
              'action_take',
              'take',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            AndroidNotificationAction(
              'action_snooze',
              'snooze +30m',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            AndroidNotificationAction(
              'action_skip',
              'skip',
              showsUserInterface: false,
              cancelNotification: true,
            ),
          ]
        : (isWater
            ? <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_drink_water',
                  'drink ${waterMl ?? 250}ml',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
                const AndroidNotificationAction(
                  'action_snooze_water',
                  'later',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ]
            : const <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_dismiss',
                  'dismiss',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ]);

    final androidDetails = AndroidNotificationDetails(
      activeChannel,
      activeChannelName,
      channelDescription: activeDesc,
      importance: isCritical ? Importance.max : Importance.high,
      priority: Priority.high,
      fullScreenIntent: fullScreenIntent,
      playSound: soundEnabled,
      enableVibration: true,
      ongoing: ongoing,
      autoCancel: autoCancel,
      vibrationPattern: isCritical
          ? NotificationConstants.criticalVibrationPattern
          : NotificationConstants.standardVibrationPattern,
      category: isCritical
          ? AndroidNotificationCategory.alarm
          : AndroidNotificationCategory.reminder,
      audioAttributesUsage: isCritical
          ? AudioAttributesUsage.alarm
          : AudioAttributesUsage.notification,
      ticker: title,
      actions: actions,
      styleInformation: styleInformation ??
          BigTextStyleInformation(
            body,
            contentTitle: title,
            summaryText: isCritical
                ? 'jal aushadhi · urgent'
                : (isMedicine ? 'jal aushadhi · now' : 'jal aushadhi · water'),
            htmlFormatBigText: false,
            htmlFormatContentTitle: false,
          ),
    );

    final darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: soundEnabled,
      categoryIdentifier: isMedicine
          ? 'med_reminder_category'
          : (isWater ? 'water_reminder_category' : 'general_alarm_category'),
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    final linuxDetails = LinuxNotificationDetails(
      urgency: isCritical
          ? LinuxNotificationUrgency.critical
          : LinuxNotificationUrgency.normal,
      suppressSound: !soundEnabled,
    );

    final windowsDetails = WindowsNotificationDetails(
      scenario: isCritical
          ? WindowsNotificationScenario.alarm
          : WindowsNotificationScenario.reminder,
    );

    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
      linux: linuxDetails,
      windows: windowsDetails,
    );
  }

  /// Resolves exact vs inexact Android schedule mode from live OS permission state.
  Future<AndroidScheduleMode> resolveAndroidScheduleMode() async {
    final exactAllowed = await _permissions.canScheduleExactAlarms();
    return exactAllowed
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required String payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    final preferredMode = await resolveAndroidScheduleMode();
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        payload: payload,
        androidScheduleMode: preferredMode,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } on PlatformException catch (e) {
      if (preferredMode != AndroidScheduleMode.inexactAllowWhileIdle &&
          (e.code.toLowerCase().contains('exact') ||
              (e.message?.toLowerCase().contains('exact') ?? false))) {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          payload: payload,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      } else {
        rethrow;
      }
    }
  }

  /// Fires an immediate alert notification paired with tactile vibration.
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
    bool isCritical = false,
    bool? soundEnabled,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      final effectiveSound =
          soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      unawaited(_vibration.alert());

      await _plugin.show(
        id: id,
        title: title.toLowerCase(),
        body: body.toLowerCase(),
        notificationDetails: createAlarmNotificationDetails(
          title: title,
          body: body,
          isCritical: isCritical,
          soundEnabled: effectiveSound,
          ongoing: isCritical,
          fullScreenIntent: isCritical,
          autoCancel: !isCritical,
          styleInformation: BigTextStyleInformation(
            body.toLowerCase(),
            contentTitle: title.toLowerCase(),
            summaryText: isCritical ? 'jal aushadhi · urgent' : 'jal aushadhi · now',
            htmlFormatBigText: false,
            htmlFormatContentTitle: false,
          ),
        ),
        payload: 'alert_$id',
      );
    } catch (e) {
      _bootstrap.logNonTestError('showImmediateAlert', e);
    }
  }

  /// Displays a notification for vault export, restore, or integrity operations.
  Future<void> showVaultNotification({
    required String title,
    required String body,
    int id = NotificationConstants.vaultNotificationId,
  }) async {
    try {
      await _bootstrap
          .ensureInitialized()
          .timeout(const Duration(milliseconds: 300), onTimeout: () {});
      final androidDetails = AndroidNotificationDetails(
        NotificationConstants.vaultChannelId,
        NotificationConstants.vaultChannelName,
        channelDescription: NotificationConstants.vaultChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        ongoing: false,
        autoCancel: true,
        icon: '@mipmap/ic_launcher',
        actions: const <AndroidNotificationAction>[
          AndroidNotificationAction(
            'action_dismiss',
            'dismiss',
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
        styleInformation: BigTextStyleInformation(
          body.toLowerCase(),
          contentTitle: title.toLowerCase(),
          summaryText: 'jal aushadhi · backup',
        ),
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        categoryIdentifier: 'general_alarm_category',
      );
      final details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
        linux: const LinuxNotificationDetails(),
        windows: const WindowsNotificationDetails(),
      );
      await _plugin
          .show(
            id: id,
            title: title.toLowerCase(),
            body: body.toLowerCase(),
            notificationDetails: details,
            payload: 'vault_$id',
          )
          .timeout(const Duration(milliseconds: 300), onTimeout: () {});
    } catch (e) {
      _bootstrap.logNonTestError('showVaultNotification', e);
    }
  }

  /// Schedules or cancels recurring reminder notifications for [med].
  Future<void> scheduleMedicineReminder(
    Medicine med, {
    bool? soundEnabled,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      if (!med.isActive || med.isAsNeeded) {
        await cancelMedicineReminder(med.id);
        return;
      }

      final effectiveSound =
          soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final clock = ClockTime.parse(med.scheduledTime);
      final weekdays = med.scheduledWeekdays;
      final urgentTag = med.isCritical ? 'urgent · ' : '';
      final title = '$urgentTag${med.name.toLowerCase()}';
      final body =
          '${med.dosage}${med.unit} · ${med.foodTiming.toLowerCase()}${med.instructions.isNotEmpty ? ' · ${med.instructions.toLowerCase()}' : ''}';
      final details = createAlarmNotificationDetails(
        title: title,
        body: body,
        isCritical: med.isCritical,
        isMedicine: true,
        soundEnabled: effectiveSound,
        ongoing: true,
        fullScreenIntent: med.isCritical,
        autoCancel: false,
      );

      final now = tz.TZDateTime.now(tz.local);

      if (weekdays.length == 7) {
        for (int wd = 1; wd <= 7; wd++) {
          await _plugin.cancel(
            id: NotificationConstants.medicineReminderId(med.id, weekdayOffset: wd),
          );
        }
        var scheduledDate = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          clock.hour,
          clock.minute,
        );
        if (scheduledDate.isBefore(now)) {
          scheduledDate = tz.TZDateTime(
            tz.local,
            now.year,
            now.month,
            now.day + 1,
            clock.hour,
            clock.minute,
          );
        }
        await _zonedScheduleWithFallback(
          id: NotificationConstants.medicineReminderId(med.id, weekdayOffset: 0),
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: details,
          payload: med.id,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(
          id: NotificationConstants.medicineReminderId(med.id, weekdayOffset: 0),
        );
        for (int wd = 1; wd <= 7; wd++) {
          final slotId =
              NotificationConstants.medicineReminderId(med.id, weekdayOffset: wd);
          if (!weekdays.contains(wd)) {
            await _plugin.cancel(id: slotId);
            continue;
          }
          var scheduledDate = tz.TZDateTime(
            tz.local,
            now.year,
            now.month,
            now.day,
            clock.hour,
            clock.minute,
          );
          while (scheduledDate.weekday != wd || scheduledDate.isBefore(now)) {
            scheduledDate = tz.TZDateTime(
              tz.local,
              scheduledDate.year,
              scheduledDate.month,
              scheduledDate.day + 1,
              clock.hour,
              clock.minute,
            );
          }
          await _zonedScheduleWithFallback(
            id: slotId,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: details,
            payload: med.id,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      }

      await scheduleFollowUpReminders(
        med,
        soundEnabled: effectiveSound,
        referenceNow: now,
      );
    } catch (e) {
      _bootstrap.logNonTestError('scheduleMedicineReminder', e);
    }
  }

  /// Schedules one-shot follow-up reminders (+15m, +30m) for today's due [med]
  /// until marked taken or skipped. Skips past follow-ups and completed doses.
  Future<void> scheduleFollowUpReminders(
    Medicine med, {
    bool? soundEnabled,
    DateTime? referenceNow,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      await cancelFollowUpAlerts(med.id);
      if (!med.isActive || med.isAsNeeded) return;

      final nowLocal = referenceNow ?? tz.TZDateTime.now(tz.local);
      final weekdays = med.scheduledWeekdays;
      if (!weekdays.contains(nowLocal.weekday)) return;

      final todayLogs = await _db.getDoseLogs(date: nowLocal);
      final isHandledToday = todayLogs.any(
        (log) =>
            log.medicineId == med.id &&
            (log.action.toLowerCase() == 'taken' ||
                log.action.toLowerCase() == 'skip' ||
                log.action.toLowerCase() == 'snooze'),
      );
      if (isHandledToday) return;

      final effectiveSound =
          soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final clock = ClockTime.parse(med.scheduledTime);
      final dueToday = tz.TZDateTime(
        tz.local,
        nowLocal.year,
        nowLocal.month,
        nowLocal.day,
        clock.hour,
        clock.minute,
      );
      final urgentTag = med.isCritical ? 'urgent · ' : '';
      final title = 'still due · $urgentTag${med.name.toLowerCase()}';
      final body =
          '${med.dosage}${med.unit} · ${med.foodTiming.toLowerCase()}${med.instructions.isNotEmpty ? ' · ${med.instructions.toLowerCase()}' : ''}';
      final details = createAlarmNotificationDetails(
        title: title,
        body: body,
        isCritical: med.isCritical,
        isMedicine: true,
        soundEnabled: effectiveSound,
        ongoing: true,
        fullScreenIntent: med.isCritical,
        autoCancel: false,
      );

      for (int attempt = 1;
          attempt <= NotificationConstants.followUpMaxCount;
          attempt++) {
        final followUpAt = dueToday.add(
          Duration(minutes: attempt * NotificationConstants.followUpIntervalMinutes),
        );
        if (!followUpAt.isAfter(nowLocal)) continue;
        await _zonedScheduleWithFallback(
          id: NotificationConstants.medicineFollowUpId(
            med.id,
            attempt: attempt,
          ),
          title: title,
          body: body,
          scheduledDate: followUpAt,
          notificationDetails: details,
          payload: med.id,
        );
      }
    } catch (e) {
      _bootstrap.logNonTestError('scheduleFollowUpReminders', e);
    }
  }

  /// Cancels any pending follow-up repeat reminders for [medId].
  Future<void> cancelFollowUpAlerts(String medId) async {
    try {
      await _bootstrap.ensureInitialized();
      for (int attempt = 1;
          attempt <= NotificationConstants.followUpMaxCount;
          attempt++) {
        await _plugin.cancel(
          id: NotificationConstants.medicineFollowUpId(
            medId,
            attempt: attempt,
          ),
        );
      }
    } catch (e) {
      _bootstrap.logNonTestError('cancelFollowUpAlerts', e);
    }
  }

  /// Cancels scheduled reminders, active snooze, and low-stock alert for [medId].
  Future<void> cancelMedicineReminder(
    String medId, {
    bool cancelSnoozeAndLowStock = true,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      for (int offset = 0; offset <= 7; offset++) {
        await _plugin.cancel(
          id: NotificationConstants.medicineReminderId(
            medId,
            weekdayOffset: offset,
          ),
        );
      }
      if (cancelSnoozeAndLowStock) {
        await cancelSnoozeAlert(medId);
        await cancelLowStockAlert(medId);
      } else {
        await cancelFollowUpAlerts(medId);
      }
    } catch (e) {
      _bootstrap.logNonTestError('cancelMedicineReminder', e);
    }
  }

  /// Schedules a snooze notification for [med] after [minutes].
  Future<void> scheduleSnoozeAlert(
    Medicine med, {
    int minutes = 30,
    bool? soundEnabled,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      await cancelFollowUpAlerts(med.id);
      final effectiveSound =
          soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      final id = NotificationConstants.medicineSnoozeId(med.id);
      final title = 'snooze · ${med.name.toLowerCase()}';
      final body =
          '${med.dosage}${med.unit} · ${med.foodTiming.toLowerCase()}${med.instructions.isNotEmpty ? ' · ${med.instructions.toLowerCase()}' : ''}';

      await _zonedScheduleWithFallback(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: createAlarmNotificationDetails(
          title: title,
          body: body,
          isCritical: med.isCritical,
          isMedicine: true,
          soundEnabled: effectiveSound,
          ongoing: true,
          fullScreenIntent: med.isCritical,
          autoCancel: false,
        ),
        payload: med.id,
      );
    } catch (e) {
      _bootstrap.logNonTestError('scheduleSnoozeAlert', e);
    }
  }

  /// Cancels any active snooze alert and pending follow-up reminders for [medId].
  Future<void> cancelSnoozeAlert(String medId) async {
    try {
      await _bootstrap.ensureInitialized();
      await _plugin.cancel(id: NotificationConstants.medicineSnoozeId(medId));
      await cancelFollowUpAlerts(medId);
    } catch (e) {
      _bootstrap.logNonTestError('cancelSnoozeAlert', e);
    }
  }

  /// Cancels the low-stock refill alert for [medId].
  Future<void> cancelLowStockAlert(String medId) async {
    try {
      await _bootstrap.ensureInitialized();
      await _plugin.cancel(id: NotificationConstants.medicineLowStockId(medId));
    } catch (e) {
      _bootstrap.logNonTestError('cancelLowStockAlert', e);
    }
  }

  /// Reconciles low-stock refill alerts: notifies active low-stock meds and cancels cleared/paused alerts.
  Future<void> checkAndNotifyLowStock(List<Medicine> medicines) async {
    try {
      await _bootstrap.ensureInitialized();
      final settings = await _db.getUserSettings();

      for (final med in medicines) {
        final alertId = NotificationConstants.medicineLowStockId(med.id);
        if (!med.isActive || !med.isLowStock) {
          await _plugin.cancel(id: alertId);
          continue;
        }

        final refillSize = med.effectiveRefillSize;
        final title = '${med.name.toLowerCase()} running low';
        final supplyNote = med.estimatedDaysLeft != null
            ? '${med.estimatedDaysLeft}d left'
            : 'as needed';
        final body = '${med.currentStock} left · $supplyNote';
        await _plugin.show(
          id: alertId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              NotificationConstants.refillChannelId,
              NotificationConstants.refillChannelName,
              channelDescription: NotificationConstants.refillChannelDesc,
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              playSound: settings.soundEnabled,
              ongoing: false,
              autoCancel: true,
              actions: <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_refill',
                  'refilled +$refillSize',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
                const AndroidNotificationAction(
                  'action_dismiss',
                  'dismiss',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ],
              styleInformation: BigTextStyleInformation(
                body,
                contentTitle: title,
                summaryText: 'jal aushadhi · refill',
                htmlFormatBigText: false,
                htmlFormatContentTitle: false,
              ),
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: settings.soundEnabled,
              categoryIdentifier: 'general_alarm_category',
            ),
            macOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: settings.soundEnabled,
              categoryIdentifier: 'general_alarm_category',
            ),
            linux: LinuxNotificationDetails(
              suppressSound: !settings.soundEnabled,
            ),
            windows: const WindowsNotificationDetails(),
          ),
          payload: med.id,
        );
      }
    } catch (e) {
      _bootstrap.logNonTestError('checkAndNotifyLowStock', e);
    }
  }

  /// Schedules a daily repeating or one-off water reminder, honoring exact [scheduledAt] if supplied.
  Future<void> scheduleWaterReminder({
    required int id,
    required String timeStr,
    DateTime? scheduledAt,
    required int ml,
    required String label,
    int? dailyTargetMl,
    int? pauseAfterMealMinutes,
    String? mealBufferNote,
    bool repeating = true,
    bool soundEnabled = true,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      if (ml <= 0) return;
      final clock = ClockTime.parse(timeStr);
      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = scheduledAt != null
          ? tz.TZDateTime.from(scheduledAt, tz.local)
          : tz.TZDateTime(
              tz.local,
              now.year,
              now.month,
              now.day,
              clock.hour,
              clock.minute,
            );
      if (scheduledDate.isBefore(now)) {
        if (!repeating) return;
        scheduledDate = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day + 1,
          clock.hour,
          clock.minute,
        );
      }

      final body = '$ml ml · ${label.toLowerCase()}';
      const title = 'water time';

      await _zonedScheduleWithFallback(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: createAlarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          soundEnabled: soundEnabled,
          ongoing: false,
          fullScreenIntent: false,
          autoCancel: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
        matchDateTimeComponents: repeating ? DateTimeComponents.time : null,
      );
    } catch (e) {
      _bootstrap.logNonTestError('scheduleWaterReminder', e);
    }
  }

  /// Schedules all water cadence reminders serially, separating recurring baseline slots (101..160)
  /// from one-off today catch-up slots (161..190) so completed or missed slots never break tomorrow's alarms.
  Future<void> scheduleAllWaterCadence(
    UserSettings settings, [
    List<WaterLog>? todayLogs,
  ]) {
    final next = _waterSerialization.then(
      (_) => _performScheduleAllWaterCadence(settings, todayLogs),
    );
    _waterSerialization = next.catchError((Object _) {});
    return next;
  }

  Future<void> _performScheduleAllWaterCadence(
    UserSettings settings,
    List<WaterLog>? todayLogs,
  ) async {
    await _bootstrap.ensureInitialized();
    final now = DateTime.now();
    final logs = todayLogs ??
        (_bootstrap.isTestEnvironment
            ? <WaterLog>[]
            : await _db.getWaterLogsForDate(now));
    final smartSlots = _schedule.generateSchedule(
      settings: settings,
      todayLogs: logs,
      referenceDate: now,
    );

    // Clear repeating baseline range (101..160) and one-off catch-up range (161..190).
    for (int wid = WaterSlotNotificationIds.baselineStartId;
        wid <= WaterSlotNotificationIds.baselineEndId;
        wid++) {
      try {
        await _plugin.cancel(id: wid);
      } catch (e) {
        _bootstrap.logNonTestError('cancelWaterSlot($wid)', e);
      }
    }
    for (int cid = WaterSlotNotificationIds.catchUpStartId;
        cid <= WaterSlotNotificationIds.catchUpEndId;
        cid++) {
      try {
        await _plugin.cancel(id: cid);
      } catch (e) {
        _bootstrap.logNonTestError('cancelWaterCatchUp($cid)', e);
      }
    }
    await cancelWaterSnoozeAlert();
    await cancelInactivityNudge();

    for (final s in smartSlots) {
      if (s.isBuffer) continue;

      if (s.isCatchUp && s.id >= WaterSlotNotificationIds.catchUpStartId) {
        if (!s.isLogged &&
            !s.isMissed &&
            s.recommendedMl > 0 &&
            s.scheduledAt.isAfter(now)) {
          await scheduleWaterReminder(
            id: s.id,
            timeStr: s.scheduledTime,
            scheduledAt: s.scheduledAt,
            ml: s.recommendedMl,
            label: s.label,
            dailyTargetMl: settings.effectiveDailyTargetMl,
            pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
            mealBufferNote: 'adaptive catch-up for today',
            repeating: false,
            soundEnabled: settings.soundEnabled,
          );
        }
        continue;
      }

      // Recurring baseline daily slot: always stays scheduled with baselineMl even if today's
      // instance was already logged or missed so tomorrow's repeating cadence never drops.
      final firstFire = (s.isLogged || s.isMissed || !s.scheduledAt.isAfter(now))
          ? CalendarDate.shiftWallClockDays(s.scheduledAt, 1)
          : s.scheduledAt;

      await scheduleWaterReminder(
        id: s.id,
        timeStr: s.scheduledTime,
        scheduledAt: firstFire,
        ml: s.baselineMl > 0 ? s.baselineMl : s.recommendedMl,
        label: s.label,
        dailyTargetMl: settings.effectiveDailyTargetMl,
        pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
        mealBufferNote: s.note,
        repeating: true,
        soundEnabled: settings.soundEnabled,
      );
    }

    // Only schedule an inactivity check-in when daily hydration deficit remains > 0.
    final consumedMl = logs.fold<int>(0, (sum, l) => sum + l.amountMl);
    final remainingDeficit = settings.effectiveDailyTargetMl - consumedMl;
    if (remainingDeficit <= 0) return;

    final nextDue = smartSlots
        .where((s) =>
            !s.isBuffer && !s.isLogged && !s.isMissed && s.recommendedMl > 0)
        .firstOrNull;
    if (nextDue == null) return;

    final today = CalendarDate.startOfDay(now);
    final wakeDt = _schedule.parseTime(settings.wakeTime, today);
    var sleepDt = _schedule.parseTime(settings.sleepTime, today);
    if (!sleepDt.isAfter(wakeDt)) {
      sleepDt = CalendarDate.shiftWallClockDays(sleepDt, 1);
    }

    DateTime anchor = wakeDt;
    if (logs.isNotEmpty) {
      anchor = logs
          .map((l) => l.timestamp)
          .reduce((a, b) => a.isAfter(b) ? a : b);
    }
    var checkInTime = anchor.add(const Duration(minutes: 150));
    final minFuture = now.add(const Duration(minutes: 15));
    if (checkInTime.isBefore(minFuture)) {
      checkInTime = minFuture;
    }

    final cutoff = sleepDt.subtract(const Duration(hours: 1));
    if (checkInTime.isAfter(wakeDt) && checkInTime.isBefore(cutoff)) {
      await scheduleInactivityNudge(
        nextDue.recommendedMl,
        settings.effectiveDailyTargetMl,
        scheduledFor: checkInTime,
        soundEnabled: settings.soundEnabled,
      );
    }
  }

  /// Schedules a water snooze reminder [minutes] from now.
  Future<void> scheduleWaterSnoozeAlert({
    int ml = 250,
    String label = 'water',
    int minutes = 15,
    bool? soundEnabled,
  }) async {
    try {
      await _bootstrap.ensureInitialized();
      final effectiveSound =
          soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      const title = 'water time';
      final body = '$ml ml · ${label.toLowerCase()}';

      await _zonedScheduleWithFallback(
        id: NotificationConstants.waterSnoozeId,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: createAlarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          soundEnabled: effectiveSound,
          ongoing: false,
          fullScreenIntent: false,
          autoCancel: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
      );
    } catch (e) {
      _bootstrap.logNonTestError('scheduleWaterSnoozeAlert', e);
    }
  }

  /// Cancels any active water snooze alert.
  Future<void> cancelWaterSnoozeAlert() async {
    try {
      await _bootstrap.ensureInitialized();
      await _plugin.cancel(id: NotificationConstants.waterSnoozeId);
    } catch (e) {
      _bootstrap.logNonTestError('cancelWaterSnoozeAlert', e);
    }
  }

  /// Cancels the water inactivity check-in alert.
  Future<void> cancelInactivityNudge() async {
    try {
      await _bootstrap.ensureInitialized();
      await _plugin.cancel(id: NotificationConstants.waterInactivityId);
    } catch (e) {
      _bootstrap.logNonTestError('cancelInactivityNudge', e);
    }
  }

  /// Schedules a non-ongoing future inactivity check-in when daily deficit remains.
  Future<void> scheduleInactivityNudge(
    int ml,
    int dailyTarget, {
    DateTime? scheduledFor,
    bool soundEnabled = true,
  }) async {
    if (ml <= 0) return;
    try {
      await _bootstrap.ensureInitialized();
      const title = 'water check-in';
      final body =
          'you haven\'t logged water in 2.5h · drink $ml ml toward your ${dailyTarget}ml goal';
      final targetTime =
          scheduledFor ?? DateTime.now().add(const Duration(minutes: 150));
      final scheduledTz = tz.TZDateTime.from(targetTime, tz.local);

      await _zonedScheduleWithFallback(
        id: NotificationConstants.waterInactivityId,
        title: title,
        body: body,
        scheduledDate: scheduledTz,
        notificationDetails: createAlarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          soundEnabled: soundEnabled,
          ongoing: false,
          fullScreenIntent: false,
          autoCancel: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_checkin',
      );
    } catch (e) {
      _bootstrap.logNonTestError('scheduleInactivityNudge', e);
    }
  }

  /// Cancels all scheduled notifications across all channels and IDs.
  Future<void> cancelAll() async {
    try {
      await _bootstrap.ensureInitialized();
      await _plugin.cancelAll();
    } catch (e) {
      _bootstrap.logNonTestError('cancelAll', e);
    }
  }
}
