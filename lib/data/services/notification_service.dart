import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';
import '../../ui/core/theme/app_colors.dart';
import '../../ui/core/theme/app_typography.dart';
import '../repositories/medicine_repository.dart';
import '../repositories/water_repository.dart';
import 'hydration_schedule_service.dart';
import 'local_db_service.dart';
import 'vibration_service.dart';
import 'widget_sync_service.dart';

@pragma('vm:entry-point')
void notificationBackgroundResponse(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.processNotificationResponse(response);
}

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  static const String channelId = 'jal_aushadhi_alarms';
  static const String channelName = 'jal aushadhi reminders';
  static const String channelDesc = 'scheduled medication doses & hydration alerts';

  static const String criticalChannelId = 'jal_aushadhi_critical_alarms';
  static const String criticalChannelName = 'jal aushadhi critical medicine alarms';
  static const String criticalChannelDesc = 'high-priority alarms for life-critical medications';

  static const String refillChannelId = 'jal_aushadhi_refill_channel';
  static const String refillChannelName = 'jal aushadhi refill alerts';
  static const String refillChannelDesc = 'advance warnings when medication inventory is low';

  static const String vaultChannelId = 'jal_aushadhi_vault_channel';
  static const String vaultChannelName = 'jal aushadhi vault & backup alerts';
  static const String vaultChannelDesc = 'vault export, restore progress and cryptographic integrity notifications';

  Future<void> init() async {
    if (_isInitialized) return;

    try {
      tz.initializeTimeZones();
      if (!kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST')) {
        try {
          final tzInfo = await FlutterTimezone.getLocalTimezone().timeout(const Duration(milliseconds: 500));
          tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
        } catch (_) {
          _setFallbackTimezone();
        }
      } else {
        _setFallbackTimezone();
      }

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      final darwinCategories = <DarwinNotificationCategory>[
        DarwinNotificationCategory(
          'med_reminder_category',
          actions: <DarwinNotificationAction>[
            DarwinNotificationAction.plain('action_take', 'take'),
            DarwinNotificationAction.plain('action_snooze', 'snooze +30m'),
            DarwinNotificationAction.plain('action_skip', 'skip', options: <DarwinNotificationActionOption>{
              DarwinNotificationActionOption.destructive,
            }),
          ],
        ),
        DarwinNotificationCategory(
          'water_reminder_category',
          actions: <DarwinNotificationAction>[
            DarwinNotificationAction.plain('action_drink_water', 'drink'),
            DarwinNotificationAction.plain('action_snooze_water', 'snooze +15m'),
          ],
        ),
        DarwinNotificationCategory(
          'general_alarm_category',
          actions: <DarwinNotificationAction>[
            DarwinNotificationAction.plain('action_dismiss', 'dismiss'),
          ],
        ),
      ];

      final darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        notificationCategories: darwinCategories,
      );
      final initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
        onDidReceiveBackgroundNotificationResponse: notificationBackgroundResponse,
      );

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        // 1. Standard alarms channel
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDesc,
            importance: Importance.max,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 500, 200, 500, 200, 800]),
            playSound: true,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );

        // 2. Critical medication alarm channel (continuous pattern, loud alarm stream)
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            criticalChannelId,
            criticalChannelName,
            description: criticalChannelDesc,
            importance: Importance.max,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 800, 250, 800, 250, 1200]),
            playSound: true,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        );

        // 3. Low stock refill alerts channel
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            refillChannelId,
            refillChannelName,
            description: refillChannelDesc,
            importance: Importance.high,
            enableVibration: true,
            playSound: true,
          ),
        );

        // 4. Vault & backup operations channel
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            vaultChannelId,
            vaultChannelName,
            description: vaultChannelDesc,
            importance: Importance.high,
            enableVibration: true,
            playSound: true,
          ),
        );

        // Request runtime notification permission (Android 13+)
        await androidPlugin.requestNotificationsPermission();
        // Request exact alarm scheduling permission (Android 12+)
        await androidPlugin.requestExactAlarmsPermission();
      }

      _isInitialized = true;
    } catch (_) {
      // Graceful fallback in headless/test environments
    }
  }

  void _setFallbackTimezone() {
    try {
      final localOffset = DateTime.now().timeZoneOffset;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == localOffset) {
          tz.setLocalLocation(loc);
          break;
        }
      }
    } catch (_) {}
  }

  Future<bool> requestNotificationPermissions() async {
    try {
      await init();
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final notifGranted = await androidPlugin.requestNotificationsPermission();
        await androidPlugin.requestExactAlarmsPermission();
        return notifGranted ?? false;
      }
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        final res = await iosPlugin.requestPermissions(alert: true, badge: true, sound: true);
        return res ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> areNotificationsGranted() async {
    try {
      await init().timeout(const Duration(milliseconds: 250), onTimeout: () {});
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin.areNotificationsEnabled().timeout(const Duration(milliseconds: 250), onTimeout: () => false)) ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _handleNotificationResponse(NotificationResponse response) async {
    await processNotificationResponse(response);
  }

  Future<void> processNotificationResponse(NotificationResponse response) async {
    final actionId = response.actionId;

    // Notifications cannot be swiped away and must only be dismissed via explicit notification actions.
    // If the notification body was tapped without an action, do not dismiss or perform action logic.
    if (actionId == null || actionId.isEmpty) return;

    if (actionId == 'action_dismiss') {
      if (response.id != null) {
        try {
          await _plugin.cancel(id: response.id!);
        } catch (_) {}
      }
      return;
    }

    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      if (payload.startsWith('water_')) {
        // payload format: water_<ml>_<label>
        final parts = payload.split('_');
        final ml = parts.length > 1 ? (int.tryParse(parts[1]) ?? 250) : 250;
        final label = parts.length > 2 ? parts.sublist(2).join('_') : 'cadence';

        if (actionId == 'action_drink_water') {
          final repo = WaterRepository();
          await repo.logWater(ml, mealContext: '$label (notification)');
          VibrationService.instance.tap();
          final settings = await LocalDbService.instance.getUserSettings();
          final todayLogs = await LocalDbService.instance.getWaterLogsForDate(DateTime.now());
          await scheduleAllWaterCadence(settings, todayLogs);
          await WidgetSyncService.instance.syncWidgets();
        } else if (actionId == 'action_snooze_water' || actionId == 'action_snooze') {
          await scheduleWaterSnoozeAlert(ml: ml, label: label, minutes: 15);
          VibrationService.instance.selection();
        }
        return;
      }

      final repo = MedicineRepository();
      final meds = await repo.getMedicines();
      final med = meds.cast<Medicine?>().firstWhere((m) => m?.id == payload, orElse: () => null);
      if (med == null) return;

      if (actionId == 'action_take') {
        await repo.toggleDose(med, 'taken');
        VibrationService.instance.tap();
      } else if (actionId == 'action_snooze') {
        await repo.toggleDose(med, 'snooze', snoozeMinutes: 30);
        VibrationService.instance.selection();
      } else if (actionId == 'action_skip') {
        await repo.toggleDose(med, 'skip');
      }
    } catch (_) {}
  }

  @visibleForTesting
  NotificationDetails createAlarmNotificationDetails({
    required String title,
    required String body,
    bool isCritical = false,
    bool isMedicine = false,
    bool isWater = false,
    int? waterMl,
    StyleInformation? styleInformation,
  }) =>
      _alarmNotificationDetails(
        title: title,
        body: body,
        isCritical: isCritical,
        isMedicine: isMedicine,
        isWater: isWater,
        waterMl: waterMl,
        styleInformation: styleInformation,
      );

  NotificationDetails _alarmNotificationDetails({
    required String title,
    required String body,
    bool isCritical = false,
    bool isMedicine = false,
    bool isWater = false,
    int? waterMl,
    StyleInformation? styleInformation,
  }) {
    final activeChannel = isCritical ? criticalChannelId : channelId;
    final activeChannelName = isCritical ? criticalChannelName : channelName;
    final activeDesc = isCritical ? criticalChannelDesc : channelDesc;

    final actions = isMedicine
        ? <AndroidNotificationAction>[
            const AndroidNotificationAction(
              'action_take',
              'take',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            const AndroidNotificationAction(
              'action_snooze',
              'snooze +30m',
              showsUserInterface: false,
              cancelNotification: true,
            ),
            const AndroidNotificationAction(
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
                  'snooze +15m',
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
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      enableVibration: true,
      ongoing: true,
      autoCancel: false,
      vibrationPattern: isCritical
          ? Int64List.fromList([0, 800, 250, 800, 250, 1200])
          : Int64List.fromList([0, 500, 200, 500, 200, 800]),
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      ticker: title,
      actions: actions,
      styleInformation: styleInformation ??
          BigTextStyleInformation(
            body,
            contentTitle: title,
            summaryText: isCritical
                ? 'CRITICAL MEDICATION ALARM'
                : (isMedicine ? 'MEDICATION DOSE' : 'WATER REMINDER'),
            htmlFormatBigText: true,
            htmlFormatContentTitle: true,
          ),
    );

    final darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: isMedicine
          ? 'med_reminder_category'
          : (isWater ? 'water_reminder_category' : 'general_alarm_category'),
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    return NotificationDetails(android: androidDetails, iOS: darwinDetails);
  }

  /// Fire an immediate high-priority alarm notification with physical vibration
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
    bool isCritical = false,
  }) async {
    try {
      await init();
      VibrationService.instance.alert();

      await _plugin.show(
        id: id,
        title: title.toLowerCase(),
        body: body.toLowerCase(),
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: isCritical,
          styleInformation: BigTextStyleInformation(
            body,
            contentTitle: title,
            summaryText: isCritical ? 'CRITICAL ALERT' : 'IMMEDIATE REMINDER',
          ),
        ),
        payload: 'alert_$id',
      );
    } catch (_) {}
  }

  /// Displays an immediate system notification for vault export, restore or integrity events
  Future<void> showVaultNotification({
    required String title,
    required String body,
    int id = 9991,
  }) async {
    try {
      await init().timeout(const Duration(milliseconds: 300), onTimeout: () {});
      final androidDetails = AndroidNotificationDetails(
        vaultChannelId,
        vaultChannelName,
        channelDescription: vaultChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        ongoing: true,
        autoCancel: false,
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
          body,
          contentTitle: title,
          summaryText: 'CRYPTOGRAPHIC VAULT INTEGRITY',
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
    } catch (_) {}
  }

  /// Schedule daily medicine reminder at scheduledTime ("HH:mm")
  Future<void> scheduleMedicineReminder(Medicine med) async {
    try {
      await init();
      final parts = med.scheduledTime.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduledDate.isBefore(now)) {
        scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, hour, minute);
      }

      final id = (med.id.hashCode & 0x7FFFFFFF);
      final criticalTag = med.isCritical ? '[critical] ' : '';
      final title = '${criticalTag}time for ${med.name}';
      final body =
          '${med.dosage}${med.unit} · ${med.foodTiming}${med.instructions.isNotEmpty ? ' · ${med.instructions}' : ''}';

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: med.isCritical,
          isMedicine: true,
        ),
        payload: med.id,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  /// Schedule water reminder at specific time ("HH:mm")
  Future<void> scheduleWaterReminder({
    required int id,
    required String timeStr,
    required int ml,
    required String label,
    int? dailyTargetMl,
    int? cumulativeProgressMl,
    int? pauseAfterMealMinutes,
    String? mealBufferNote,
  }) async {
    try {
      await init();
      final parts = timeStr.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduledDate.isBefore(now)) {
        scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, hour, minute);
      }

      final bufferNote = mealBufferNote ??
          (pauseAfterMealMinutes != null
              ? '${pauseAfterMealMinutes}m meal buffer pause'
              : 'optimal digestion separation');

      final progressNote = (cumulativeProgressMl != null && dailyTargetMl != null && dailyTargetMl > 0)
          ? ' · progress: $cumulativeProgressMl/${dailyTargetMl}ml (${((cumulativeProgressMl / dailyTargetMl) * 100).round()}%)'
          : (dailyTargetMl != null && dailyTargetMl > 0
              ? ' · target: ${dailyTargetMl}ml'
              : '');

      final body = '$ml ml · $label · buffer: $bufferNote$progressNote';
      const title = 'water reminder';

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  /// Schedule a snooze alert for a water reminder
  Future<void> scheduleWaterSnoozeAlert({int ml = 250, String label = 'water', int minutes = 15}) async {
    try {
      await init();
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      const id = 199;
      final title = 'snooze: water reminder';
      final body = '$ml ml · $label (snoozed ${minutes}m)';

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {}
  }

  /// Cancel water snooze alert
  Future<void> cancelWaterSnoozeAlert() async {
    try {
      await init();
      await _plugin.cancel(id: 199);
    } catch (_) {}
  }

  /// Cancel medicine reminder
  Future<void> cancelMedicineReminder(String medId) async {
    try {
      await init();
      final id = (medId.hashCode & 0x7FFFFFFF);
      await _plugin.cancel(id: id);
      await cancelSnoozeAlert(medId);
    } catch (_) {}
  }

  /// Schedule a snooze alert for a medicine (e.g. in 15 or 30 minutes)
  Future<void> scheduleSnoozeAlert(Medicine med, {int minutes = 15}) async {
    try {
      await init();
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      final id = ((med.id.hashCode & 0x7FFFFFFF) + 100000) & 0x7FFFFFFF;
      final title = 'snooze: ${med.name}';
      final body =
          'time to take ${med.dosage}${med.unit} (${med.foodTiming})${med.instructions.isNotEmpty ? ' · ${med.instructions}' : ''}';

      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: med.isCritical,
          isMedicine: true,
        ),
        payload: med.id,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {}
  }

  /// Cancel snooze alert for a medicine
  Future<void> cancelSnoozeAlert(String medId) async {
    try {
      await init();
      final id = ((medId.hashCode & 0x7FFFFFFF) + 100000) & 0x7FFFFFFF;
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  /// Check inventory and notify if active medications have low stock
  Future<void> checkAndNotifyLowStock(List<Medicine> medicines) async {
    try {
      await init();
      final lowStock = medicines.where((m) => m.isActive && m.isLowStock).toList();
      if (lowStock.isEmpty) return;

      for (final med in lowStock) {
        final alertId = (med.id.hashCode & 0x7FFFFFFF) + 50000;
        final title = 'refill alert: ${med.name}';
        final body = 'only ${med.currentStock} left (${med.estimatedDaysLeft}d remaining)';
        await _plugin.show(
          id: alertId,
          title: title,
          body: body,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              refillChannelId,
              refillChannelName,
              channelDescription: refillChannelDesc,
              importance: Importance.high,
              priority: Priority.high,
              ongoing: true,
              autoCancel: false,
              actions: const <AndroidNotificationAction>[
                AndroidNotificationAction(
                  'action_dismiss',
                  'dismiss',
                  showsUserInterface: false,
                  cancelNotification: true,
                ),
              ],
              styleInformation: BigTextStyleInformation(
                body,
                contentTitle: title,
                summaryText: 'MEDICATION INVENTORY WARNING',
              ),
            ),
            iOS: const DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
              categoryIdentifier: 'general_alarm_category',
            ),
          ),
          payload: med.id,
        );
      }
    } catch (_) {}
  }

  /// Schedule all daily water cadence slots from UserSettings using smart circadian distribution
  /// and adaptive deficit recalibration based on today's intake
  Future<void> scheduleAllWaterCadence(UserSettings settings, [List<WaterLog>? todayLogs]) async {
    await init();
    final isTest = Platform.environment.containsKey('FLUTTER_TEST');
    final logs = todayLogs ?? (isTest ? <WaterLog>[] : await LocalDbService.instance.getWaterLogsForDate(DateTime.now()));
    final smartSlots = HydrationScheduleService.instance.generateSchedule(
      settings: settings,
      todayLogs: logs,
    );

    // Clear prior water alarms (IDs 101 to 160)
    for (int wid = 101; wid <= 160; wid++) {
      try {
        await _plugin.cancel(id: wid);
      } catch (_) {}
    }
    await cancelWaterSnoozeAlert();

    int cumulativeMl = logs.fold<int>(0, (sum, l) => sum + l.amountMl);
    for (final s in smartSlots) {
      if (s.isBuffer) continue;
      // Skip past slots that were missed or already logged
      if (s.isLogged || s.isMissed) continue;

      cumulativeMl += s.recommendedMl;
      await scheduleWaterReminder(
        id: s.id,
        timeStr: s.scheduledTime,
        ml: s.recommendedMl,
        label: s.label,
        dailyTargetMl: settings.effectiveDailyTargetMl,
        cumulativeProgressMl: cumulativeMl,
        pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
        mealBufferNote: s.isCatchUp ? '⚡ adaptive catch-up' : s.note,
      );
    }

    // Smart Inactivity Nudge for forgetful users:
    // If during waking hours and >2.5h have passed without any water log, trigger gentle check-in alert!
    final now = DateTime.now();
    final wakeDt = HydrationScheduleService.instance.parseTime(settings.wakeTime, now);
    final sleepDt = HydrationScheduleService.instance.parseTime(settings.sleepTime, now);

    if (now.isAfter(wakeDt) && now.isBefore(sleepDt.subtract(const Duration(hours: 1)))) {
      DateTime lastIntakeTime = wakeDt;
      if (logs.isNotEmpty) {
        lastIntakeTime = logs.map((l) => l.timestamp).reduce((a, b) => a.isAfter(b) ? a : b);
      }

      final minutesSinceLastIntake = now.difference(lastIntakeTime).inMinutes;
      if (minutesSinceLastIntake >= 150) {
        final nextDue = smartSlots.where((s) => !s.isBuffer && !s.isLogged && !s.isMissed).firstOrNull;
        final nudgeMl = nextDue?.recommendedMl ?? 300;
        await scheduleInactivityNudge(nudgeMl, settings.effectiveDailyTargetMl);
      }
    }
  }

  /// Proactive check-in alarm for forgetful users who haven't logged water in 2.5+ hours
  Future<void> scheduleInactivityNudge(int ml, int dailyTarget) async {
    try {
      await init();
      const id = 195;
      const title = 'water check-in';
      final body = 'you haven\'t logged water in 2.5h · drink $ml ml to stay on track for your ${dailyTarget}ml goal';

      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          waterMl: ml,
        ),
        payload: 'water_${ml}_checkin',
      );
    } catch (_) {}
  }

  /// Displays an in-app full notification reader modal with complete text wrapping
  /// so users can read the complete un-truncated text in an accessible modal.
  void showNotificationModal(
    BuildContext context, {
    required String title,
    required String body,
    String? time,
    String? category,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: AppColors.border, width: 1.2),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 14,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (category != null && category.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            border: Border.all(color: AppColors.border),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            category.toUpperCase(),
                            style: AppTypography.mono(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppColors.slateBlue,
                            ),
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      if (time != null && time.isNotEmpty)
                        Text(
                          time,
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    title,
                    style: AppTypography.sans(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SelectableText(
                      body,
                      style: AppTypography.sans(
                        fontSize: 14.5,
                        color: AppColors.textPrimary,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'dismiss',
                        style: AppTypography.sans(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Reschedule all active reminders (water & medicines) on boot or settings change
  Future<void> rescheduleAll({
    required UserSettings settings,
    required List<Medicine> medicines,
  }) async {
    await init();
    await cancelAll();
    await scheduleAllWaterCadence(settings);
    for (final med in medicines) {
      if (med.isActive) {
        await scheduleMedicineReminder(med);
      }
    }
  }

  /// Cancel all scheduled alarms
  Future<void> cancelAll() async {
    try {
      await init();
      await _plugin.cancelAll();
    } catch (_) {}
  }
}
