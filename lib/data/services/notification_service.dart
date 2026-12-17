import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../core/platform/runtime_platform.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';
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
  static NotificationService instance = NotificationService();

  final FlutterLocalNotificationsPlugin _plugin;
  final LocalDbService? _dbService;
  final HydrationScheduleService? _scheduleService;
  final VibrationService? _vibrationService;
  final WidgetSyncService? _widgetSyncService;
  final MedicineRepository? _medicineRepo;
  final WaterRepository? _waterRepo;
  final bool? _isTestOverride;

  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    LocalDbService? dbService,
    HydrationScheduleService? scheduleService,
    VibrationService? vibrationService,
    WidgetSyncService? widgetSyncService,
    MedicineRepository? medicineRepo,
    WaterRepository? waterRepo,
    bool? isTestOverride,
  })  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _dbService = dbService,
        _scheduleService = scheduleService,
        _vibrationService = vibrationService,
        _widgetSyncService = widgetSyncService,
        _medicineRepo = medicineRepo,
        _waterRepo = waterRepo,
        _isTestOverride = isTestOverride;

  LocalDbService get _db => _dbService ?? LocalDbService.instance;
  HydrationScheduleService get _schedule => _scheduleService ?? HydrationScheduleService.instance;
  VibrationService get _vibration => _vibrationService ?? VibrationService.instance;
  WidgetSyncService get _widgetSync => _widgetSyncService ?? WidgetSyncService.instance;
  bool get _isTest => _isTestOverride ?? RuntimePlatform.isTestEnvironment;

  void _logNonTestError(String action, Object error) {
    if (kDebugMode && !_isTest) {
      debugPrint('NotificationService [$action]: $error');
    }
  }

  bool _isInitialized = false;

  static const String channelId = 'jal_aushadhi_alarms';
  static const String channelName = 'jal aushadhi reminders';
  static const String channelDesc = 'scheduled medication doses & hydration alerts';

  static const String silentChannelId = 'jal_aushadhi_alarms_silent';
  static const String silentChannelName = 'jal aushadhi silent reminders';
  static const String silentChannelDesc = 'silent visual reminders when notification sound is disabled';

  static const String criticalChannelId = 'jal_aushadhi_critical_alarms';
  static const String criticalChannelName = 'jal aushadhi critical medicine alarms';
  static const String criticalChannelDesc = 'high-priority alarms for life-critical medications';

  static const String silentCriticalChannelId = 'jal_aushadhi_critical_alarms_silent';
  static const String silentCriticalChannelName = 'jal aushadhi silent critical alarms';
  static const String silentCriticalChannelDesc = 'silent high-priority reminders for critical medications';

  static const String refillChannelId = 'jal_aushadhi_refill_channel';
  static const String refillChannelName = 'jal aushadhi refill alerts';
  static const String refillChannelDesc = 'advance warnings when medication inventory is low';

  static const String vaultChannelId = 'jal_aushadhi_vault_channel';
  static const String vaultChannelName = 'jal aushadhi vault & backup alerts';
  static const String vaultChannelDesc = 'vault export, restore progress and integrity notifications';

  static const int waterInactivityId = 195;
  static const int waterSnoozeId = 199;

  /// Deterministic 31-bit FNV-1a hash so notification IDs never shift across app restarts.
  static int fnv1a32(String input) {
    const int fnvPrime = 0x01000193;
    int hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  /// Non-overlapping ID range: 50,000,000..449,999,999 (offsets 0..7 per medicine).
  static int medicineReminderId(String medId, {int weekdayOffset = 0}) =>
      50000000 + (fnv1a32(medId) % 50000000) * 8 + weekdayOffset.clamp(0, 7);

  /// Non-overlapping ID range: 500,000,000..599,999,999.
  static int medicineSnoozeId(String medId) =>
      500000000 + (fnv1a32(medId) % 100000000);

  /// Non-overlapping ID range: 700,000,000..799,999,999.
  static int medicineLowStockId(String medId) =>
      700000000 + (fnv1a32(medId) % 100000000);

  Future<void> init() async {
    if (_isInitialized) return;

    try {
      tz.initializeTimeZones();
      if (!kIsWeb && !_isTest) {
        try {
          final tzInfo = await FlutterTimezone.getLocalTimezone().timeout(const Duration(milliseconds: 500));
          tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
        } catch (e) {
          _logNonTestError('getLocalTimezone', e);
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

        // 2b. Silent variants for Android channels (channel sound is immutable once created)
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            silentChannelId,
            silentChannelName,
            description: silentChannelDesc,
            importance: Importance.high,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 500, 200, 500, 200, 800]),
            playSound: false,
          ),
        );
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            silentCriticalChannelId,
            silentCriticalChannelName,
            description: silentCriticalChannelDesc,
            importance: Importance.max,
            enableVibration: true,
            vibrationPattern: Int64List.fromList([0, 800, 250, 800, 250, 1200]),
            playSound: false,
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
    } catch (e) {
      _logNonTestError('init', e);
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
    } catch (e) {
      _logNonTestError('setFallbackTimezone', e);
    }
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
    } catch (e) {
      _logNonTestError('requestNotificationPermissions', e);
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
    } catch (e) {
      _logNonTestError('areNotificationsGranted', e);
      return false;
    }
  }

  /// Checks whether Android exact alarm scheduling is allowed (true on other platforms).
  Future<bool> canScheduleExactAlarms() async {
    try {
      await init().timeout(const Duration(milliseconds: 250), onTimeout: () {});
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin.canScheduleExactNotifications().timeout(const Duration(milliseconds: 250), onTimeout: () => true)) ?? true;
      }
      return true;
    } catch (e) {
      _logNonTestError('canScheduleExactAlarms', e);
      return true;
    }
  }

  /// Requests Android exact alarm permission and returns the resulting grant status.
  Future<bool> requestExactAlarmPermission() async {
    try {
      await init();
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestExactAlarmsPermission();
        return (await androidPlugin.canScheduleExactNotifications()) ?? false;
      }
      return true;
    } catch (e) {
      _logNonTestError('requestExactAlarmPermission', e);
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
        } on MissingPluginException {
          // Expected in unit test environments without platform channels.
        } catch (e) {
          _logNonTestError('action_dismiss', e);
        }
      }
      return;
    }

    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    try {
      final settings = await _db.getUserSettings();
      _vibration.setEnabled(settings.hapticsEnabled);

      if (payload.startsWith('water_')) {
        // payload format: water_<ml>_<label>
        final parts = payload.split('_');
        final ml = parts.length > 1 ? (int.tryParse(parts[1]) ?? 250) : 250;
        final label = parts.length > 2 ? parts.sublist(2).join('_') : 'cadence';

        if (actionId == 'action_drink_water') {
          final repo = _waterRepo ?? WaterRepository(dbService: _db);
          await repo.logWater(ml, mealContext: '$label (notification)');
          await cancelInactivityNudge();
          unawaited(_vibration.tap());
          final todayLogs = await _db.getWaterLogsForDate(DateTime.now());
          await scheduleAllWaterCadence(settings, todayLogs);
          await _widgetSync.syncWidgets();
        } else if (actionId == 'action_snooze_water' || actionId == 'action_snooze') {
          await scheduleWaterSnoozeAlert(
            ml: ml,
            label: label,
            minutes: 15,
            soundEnabled: settings.soundEnabled,
          );
          unawaited(_vibration.selection());
        }
        return;
      }

      final repo = _medicineRepo ??
          MedicineRepository(
            dbService: _db,
            notificationService: this,
            widgetSyncService: _widgetSync,
          );
      final meds = await repo.getMedicines();
      final med = meds.cast<Medicine?>().firstWhere((m) => m?.id == payload, orElse: () => null);
      if (med == null) return;

      if (actionId == 'action_take') {
        await repo.toggleDose(med, 'taken');
        unawaited(_vibration.tap());
      } else if (actionId == 'action_snooze') {
        await repo.toggleDose(med, 'snooze', snoozeMinutes: 30);
        unawaited(_vibration.selection());
      } else if (actionId == 'action_skip') {
        await repo.toggleDose(med, 'skip');
      }
    } catch (e) {
      _logNonTestError('processNotificationResponse', e);
    }
  }

  @visibleForTesting
  NotificationDetails createAlarmNotificationDetails({
    required String title,
    required String body,
    bool isCritical = false,
    bool isMedicine = false,
    bool isWater = false,
    bool soundEnabled = true,
    bool ongoing = true,
    bool fullScreenIntent = true,
    bool autoCancel = false,
    int? waterMl,
    StyleInformation? styleInformation,
  }) =>
      _alarmNotificationDetails(
        title: title,
        body: body,
        isCritical: isCritical,
        isMedicine: isMedicine,
        isWater: isWater,
        soundEnabled: soundEnabled,
        ongoing: ongoing,
        fullScreenIntent: fullScreenIntent,
        autoCancel: autoCancel,
        waterMl: waterMl,
        styleInformation: styleInformation,
      );

  NotificationDetails _alarmNotificationDetails({
    required String title,
    required String body,
    bool isCritical = false,
    bool isMedicine = false,
    bool isWater = false,
    bool soundEnabled = true,
    bool ongoing = true,
    bool fullScreenIntent = true,
    bool autoCancel = false,
    int? waterMl,
    StyleInformation? styleInformation,
  }) {
    final activeChannel = isCritical
        ? (soundEnabled ? criticalChannelId : silentCriticalChannelId)
        : (soundEnabled ? channelId : silentChannelId);
    final activeChannelName = isCritical
        ? (soundEnabled ? criticalChannelName : silentCriticalChannelName)
        : (soundEnabled ? channelName : silentChannelName);
    final activeDesc = isCritical
        ? (soundEnabled ? criticalChannelDesc : silentCriticalChannelDesc)
        : (soundEnabled ? channelDesc : silentChannelDesc);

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
      importance: ongoing ? Importance.max : Importance.high,
      priority: Priority.high,
      fullScreenIntent: fullScreenIntent,
      playSound: soundEnabled,
      enableVibration: true,
      ongoing: ongoing,
      autoCancel: autoCancel,
      vibrationPattern: isCritical
          ? Int64List.fromList([0, 800, 250, 800, 250, 1200])
          : Int64List.fromList([0, 500, 200, 500, 200, 800]),
      category: ongoing ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder,
      audioAttributesUsage: ongoing ? AudioAttributesUsage.alarm : AudioAttributesUsage.notification,
      ticker: title,
      actions: actions,
      styleInformation: styleInformation ??
          BigTextStyleInformation(
            body,
            contentTitle: title,
            summaryText: isCritical
                ? 'CRITICAL MEDICATION ALARM'
                : (isMedicine ? 'MEDICATION DOSE' : 'WATER REMINDER'),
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

    return NotificationDetails(android: androidDetails, iOS: darwinDetails);
  }

  /// Fire an immediate high-priority alarm notification with physical vibration
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
    bool isCritical = false,
    bool? soundEnabled,
  }) async {
    try {
      await init();
      final effectiveSound = soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      unawaited(_vibration.alert());

      await _plugin.show(
        id: id,
        title: title.toLowerCase(),
        body: body.toLowerCase(),
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: isCritical,
          soundEnabled: effectiveSound,
          styleInformation: BigTextStyleInformation(
            body,
            contentTitle: title,
            summaryText: isCritical ? 'CRITICAL ALERT' : 'IMMEDIATE REMINDER',
            htmlFormatBigText: false,
            htmlFormatContentTitle: false,
          ),
        ),
        payload: 'alert_$id',
      );
    } catch (e) {
      _logNonTestError('showImmediateAlert', e);
    }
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
    } catch (e) {
      _logNonTestError('showVaultNotification', e);
    }
  }

  /// Schedule medicine reminder according to its active status and frequency.
  Future<void> scheduleMedicineReminder(Medicine med, {bool? soundEnabled}) async {
    try {
      await init();
      if (!med.isActive || med.isAsNeeded) {
        await cancelMedicineReminder(med.id);
        return;
      }

      final effectiveSound = soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final parts = med.scheduledTime.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      final weekdays = med.scheduledWeekdays;
      final criticalTag = med.isCritical ? '[critical] ' : '';
      final title = '${criticalTag}time for ${med.name}';
      final body =
          '${med.dosage}${med.unit} · ${med.foodTiming}${med.instructions.isNotEmpty ? ' · ${med.instructions}' : ''}';
      final details = _alarmNotificationDetails(
        title: title,
        body: body,
        isCritical: med.isCritical,
        isMedicine: true,
        soundEnabled: effectiveSound,
      );

      final now = tz.TZDateTime.now(tz.local);

      if (weekdays.length == 7) {
        for (int wd = 1; wd <= 7; wd++) {
          await _plugin.cancel(id: medicineReminderId(med.id, weekdayOffset: wd));
        }
        var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
        if (scheduledDate.isBefore(now)) {
          scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, hour, minute);
        }
        await _plugin.zonedSchedule(
          id: medicineReminderId(med.id, weekdayOffset: 0),
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: details,
          payload: med.id,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(id: medicineReminderId(med.id, weekdayOffset: 0));
        for (int wd = 1; wd <= 7; wd++) {
          final slotId = medicineReminderId(med.id, weekdayOffset: wd);
          if (!weekdays.contains(wd)) {
            await _plugin.cancel(id: slotId);
            continue;
          }
          var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
          while (scheduledDate.weekday != wd || scheduledDate.isBefore(now)) {
            scheduledDate = scheduledDate.add(const Duration(days: 1));
          }
          await _plugin.zonedSchedule(
            id: slotId,
            title: title,
            body: body,
            scheduledDate: scheduledDate,
            notificationDetails: details,
            payload: med.id,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
          );
        }
      }
    } catch (e) {
      _logNonTestError('scheduleMedicineReminder', e);
    }
  }

  /// Schedule water reminder at specific time ("HH:mm")
  Future<void> scheduleWaterReminder({
    required int id,
    required String timeStr,
    required int ml,
    required String label,
    int? dailyTargetMl,
    int? pauseAfterMealMinutes,
    String? mealBufferNote,
    bool repeating = true,
    bool soundEnabled = true,
  }) async {
    try {
      await init();
      final parts = timeStr.split(':');
      final hour = int.tryParse(parts[0]) ?? 8;
      final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;

      final now = tz.TZDateTime.now(tz.local);
      var scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
      if (scheduledDate.isBefore(now)) {
        if (!repeating) return;
        scheduledDate = tz.TZDateTime(tz.local, now.year, now.month, now.day + 1, hour, minute);
      }

      final bufferNote = mealBufferNote ??
          (pauseAfterMealMinutes != null
              ? '${pauseAfterMealMinutes}m meal buffer pause'
              : 'optimal digestion separation');

      final targetNote = (dailyTargetMl != null && dailyTargetMl > 0)
          ? ' · target: ${dailyTargetMl}ml'
          : '';

      final body = '$ml ml · $label · buffer: $bufferNote$targetNote';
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
          soundEnabled: soundEnabled,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: repeating ? DateTimeComponents.time : null,
      );
    } catch (e) {
      _logNonTestError('scheduleWaterReminder', e);
    }
  }

  /// Schedule a snooze alert for a water reminder
  Future<void> scheduleWaterSnoozeAlert({
    int ml = 250,
    String label = 'water',
    int minutes = 15,
    bool? soundEnabled,
  }) async {
    try {
      await init();
      final effectiveSound = soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      final title = 'snooze: water reminder';
      final body = '$ml ml · $label (snoozed ${minutes}m)';

      await _plugin.zonedSchedule(
        id: waterSnoozeId,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _alarmNotificationDetails(
          title: title,
          body: body,
          isCritical: false,
          isMedicine: false,
          isWater: true,
          soundEnabled: effectiveSound,
          waterMl: ml,
        ),
        payload: 'water_${ml}_$label',
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      _logNonTestError('scheduleWaterSnoozeAlert', e);
    }
  }

  /// Cancel water snooze alert
  Future<void> cancelWaterSnoozeAlert() async {
    try {
      await init();
      await _plugin.cancel(id: waterSnoozeId);
    } catch (e) {
      _logNonTestError('cancelWaterSnoozeAlert', e);
    }
  }

  /// Cancel water inactivity check-in alert
  Future<void> cancelInactivityNudge() async {
    try {
      await init();
      await _plugin.cancel(id: waterInactivityId);
    } catch (e) {
      _logNonTestError('cancelInactivityNudge', e);
    }
  }

  /// Cancel medicine reminder (all daily/weekday IDs, snooze, and refill warning)
  Future<void> cancelMedicineReminder(String medId) async {
    try {
      await init();
      for (int offset = 0; offset <= 7; offset++) {
        await _plugin.cancel(id: medicineReminderId(medId, weekdayOffset: offset));
      }
      await cancelSnoozeAlert(medId);
      await _plugin.cancel(id: medicineLowStockId(medId));
    } catch (e) {
      _logNonTestError('cancelMedicineReminder', e);
    }
  }

  /// Schedule a snooze alert for a medicine (e.g. in 15 or 30 minutes)
  Future<void> scheduleSnoozeAlert(
    Medicine med, {
    int minutes = 15,
    bool? soundEnabled,
  }) async {
    try {
      await init();
      final effectiveSound = soundEnabled ?? (await _db.getUserSettings()).soundEnabled;
      final now = tz.TZDateTime.now(tz.local);
      final scheduledDate = now.add(Duration(minutes: minutes));
      final id = medicineSnoozeId(med.id);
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
          soundEnabled: effectiveSound,
        ),
        payload: med.id,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      _logNonTestError('scheduleSnoozeAlert', e);
    }
  }

  /// Cancel snooze alert for a medicine
  Future<void> cancelSnoozeAlert(String medId) async {
    try {
      await init();
      await _plugin.cancel(id: medicineSnoozeId(medId));
    } catch (e) {
      _logNonTestError('cancelSnoozeAlert', e);
    }
  }

  /// Check inventory and notify if active medications have low stock
  Future<void> checkAndNotifyLowStock(List<Medicine> medicines) async {
    try {
      await init();
      final lowStock = medicines.where((m) => m.isActive && m.isLowStock).toList();
      if (lowStock.isEmpty) return;
      final settings = await _db.getUserSettings();

      for (final med in lowStock) {
        final alertId = medicineLowStockId(med.id);
        final title = 'refill alert: ${med.name}';
        final supplyNote = med.estimatedDaysLeft != null
            ? '${med.estimatedDaysLeft}d remaining'
            : 'as-needed inventory low';
        final body = 'only ${med.currentStock} left ($supplyNote)';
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
              playSound: settings.soundEnabled,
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
                htmlFormatBigText: false,
                htmlFormatContentTitle: false,
              ),
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: settings.soundEnabled,
              categoryIdentifier: 'general_alarm_category',
            ),
          ),
          payload: med.id,
        );
      }
    } catch (e) {
      _logNonTestError('checkAndNotifyLowStock', e);
    }
  }

  /// Schedule all daily water cadence slots from UserSettings using smart circadian distribution.
  /// Baseline daily slots repeat daily while one-off catch-up adjustments schedule only for today.
  Future<void> scheduleAllWaterCadence(UserSettings settings, [List<WaterLog>? todayLogs]) async {
    await init();
    final now = DateTime.now();
    final logs = todayLogs ?? (_isTest ? <WaterLog>[] : await _db.getWaterLogsForDate(now));
    final smartSlots = _schedule.generateSchedule(
      settings: settings,
      todayLogs: logs,
      referenceDate: now,
    );

    // Clear prior water alarms (IDs 101 to 160), water snooze, and inactivity check-in
    for (int wid = 101; wid <= 160; wid++) {
      try {
        await _plugin.cancel(id: wid);
      } catch (e) {
        _logNonTestError('cancelWaterSlot($wid)', e);
      }
    }
    await cancelWaterSnoozeAlert();
    await cancelInactivityNudge();

    for (final s in smartSlots) {
      if (s.isBuffer) continue;
      if (s.isLogged || s.isMissed) continue;

      if (s.isCatchUp) {
        if (!s.time.isAfter(now)) continue;
        await scheduleWaterReminder(
          id: s.id,
          timeStr: s.scheduledTime,
          ml: s.recommendedMl,
          label: s.label,
          dailyTargetMl: settings.effectiveDailyTargetMl,
          pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
          mealBufferNote: 'adaptive catch-up for today',
          repeating: false,
          soundEnabled: settings.soundEnabled,
        );
      } else {
        await scheduleWaterReminder(
          id: s.id,
          timeStr: s.scheduledTime,
          ml: s.baselineMl,
          label: s.label,
          dailyTargetMl: settings.effectiveDailyTargetMl,
          pauseAfterMealMinutes: settings.pauseAfterMealMinutes,
          mealBufferNote: s.note,
          repeating: true,
          soundEnabled: settings.soundEnabled,
        );
      }
    }

    // Schedule a non-ongoing future inactivity check-in 2.5h after latest intake
    // inside waking hours (never firing an immediate full-screen alarm on app open).
    final today = DateTime(now.year, now.month, now.day);
    final wakeDt = _schedule.parseTime(settings.wakeTime, today);
    var sleepDt = _schedule.parseTime(settings.sleepTime, today);
    if (!sleepDt.isAfter(wakeDt)) {
      sleepDt = sleepDt.add(const Duration(days: 1));
    }

    DateTime anchor = wakeDt;
    if (logs.isNotEmpty) {
      anchor = logs.map((l) => l.timestamp).reduce((a, b) => a.isAfter(b) ? a : b);
    }
    var checkInTime = anchor.add(const Duration(minutes: 150));
    final minFuture = now.add(const Duration(minutes: 15));
    if (checkInTime.isBefore(minFuture)) {
      checkInTime = minFuture;
    }

    final cutoff = sleepDt.subtract(const Duration(hours: 1));
    if (checkInTime.isAfter(wakeDt) && checkInTime.isBefore(cutoff)) {
      final nextDue = smartSlots.where((s) => !s.isBuffer && !s.isLogged && !s.isMissed).firstOrNull;
      final nudgeMl = nextDue?.recommendedMl ?? 300;
      await scheduleInactivityNudge(
        nudgeMl,
        settings.effectiveDailyTargetMl,
        scheduledFor: checkInTime,
        soundEnabled: settings.soundEnabled,
      );
    }
  }

  /// Gentle scheduled check-in notification if user hasn't logged water in 2.5+ hours.
  Future<void> scheduleInactivityNudge(
    int ml,
    int dailyTarget, {
    DateTime? scheduledFor,
    bool soundEnabled = true,
  }) async {
    try {
      await init();
      const title = 'water check-in';
      final body = 'you haven\'t logged water in 2.5h · drink $ml ml toward your ${dailyTarget}ml goal';
      final targetTime = scheduledFor ?? DateTime.now().add(const Duration(minutes: 150));
      final scheduledTz = tz.TZDateTime.from(targetTime, tz.local);

      await _plugin.zonedSchedule(
        id: waterInactivityId,
        title: title,
        body: body,
        scheduledDate: scheduledTz,
        notificationDetails: _alarmNotificationDetails(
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
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      _logNonTestError('scheduleInactivityNudge', e);
    }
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
      if (med.isActive && !med.isAsNeeded) {
        await scheduleMedicineReminder(med, soundEnabled: settings.soundEnabled);
      }
    }
  }

  /// Cancel all scheduled alarms
  Future<void> cancelAll() async {
    try {
      await init();
      await _plugin.cancelAll();
    } catch (e) {
      _logNonTestError('cancelAll', e);
    }
  }
}
