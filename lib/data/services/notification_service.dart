import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../core/di/app_dependencies.dart';
import '../../core/platform/runtime_platform.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';
import '../repositories/water_repository.dart';
import 'hydration_schedule_service.dart';
import 'local_db_service.dart';
import 'notifications/alarm_response_handler.dart';
import 'notifications/alarm_scheduler.dart';
import 'notifications/notification_bootstrap.dart';
import 'notifications/notification_permission_coordinator.dart';
import 'notifications/startup_alarm_coordinator.dart';
import 'vibration_service.dart';
import 'widget_sync_service.dart';

export 'notifications/alarm_response_handler.dart'
    show
        DoseActionHandler,
        NotificationNavigationRoute,
        NotificationTargetTab,
        RefillStockHandler;
export 'notifications/notification_constants.dart';
export 'notifications/notification_permission_coordinator.dart'
    show NotificationPermissionStatus;

@pragma('vm:entry-point')
void notificationBackgroundResponse(NotificationResponse response) {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(dispatchNotificationBackgroundResponse(response));
}

/// Initializes a headless container, awaits notification init, and processes background responses.
Future<void> dispatchNotificationBackgroundResponse(
  NotificationResponse response, {
  AppDependencies? dependencies,
}) async {
  final deps = dependencies ?? AppDependencies.createDefault();
  try {
    await deps.notificationService.init();
    await deps.notificationService.processNotificationResponse(response);
  } finally {
    if (dependencies == null) {
      await deps.dbService.closeDatabase();
    }
  }
}

/// Facade coordinating notification bootstrap, permissions, alarm scheduling, and response routing.
class NotificationService {
  static const String channelId = NotificationConstants.channelId;
  static const String channelName = NotificationConstants.channelName;
  static const String channelDesc = NotificationConstants.channelDesc;

  static const String silentChannelId = NotificationConstants.silentChannelId;
  static const String silentChannelName = NotificationConstants.silentChannelName;
  static const String silentChannelDesc = NotificationConstants.silentChannelDesc;

  static const String criticalChannelId = NotificationConstants.criticalChannelId;
  static const String criticalChannelName = NotificationConstants.criticalChannelName;
  static const String criticalChannelDesc = NotificationConstants.criticalChannelDesc;

  static const String silentCriticalChannelId =
      NotificationConstants.silentCriticalChannelId;
  static const String silentCriticalChannelName =
      NotificationConstants.silentCriticalChannelName;
  static const String silentCriticalChannelDesc =
      NotificationConstants.silentCriticalChannelDesc;

  static const String refillChannelId = NotificationConstants.refillChannelId;
  static const String refillChannelName = NotificationConstants.refillChannelName;
  static const String refillChannelDesc = NotificationConstants.refillChannelDesc;

  static const String vaultChannelId = NotificationConstants.vaultChannelId;
  static const String vaultChannelName = NotificationConstants.vaultChannelName;
  static const String vaultChannelDesc = NotificationConstants.vaultChannelDesc;

  static const int waterInactivityId = NotificationConstants.waterInactivityId;
  static const int waterSnoozeId = NotificationConstants.waterSnoozeId;

  static int fnv1a32(String input) => NotificationConstants.fnv1a32(input);

  static int medicineReminderId(String medId, {int weekdayOffset = 0}) =>
      NotificationConstants.medicineReminderId(medId, weekdayOffset: weekdayOffset);

  static int medicineSnoozeId(String medId) =>
      NotificationConstants.medicineSnoozeId(medId);

  static int medicineLowStockId(String medId) =>
      NotificationConstants.medicineLowStockId(medId);

  late final FlutterLocalNotificationsPlugin plugin;
  late final NotificationBootstrap _bootstrap;
  late final NotificationPermissionCoordinator _permissions;
  late final AlarmScheduler _scheduler;
  late final AlarmResponseHandler _responseHandler;
  late final StartupAlarmCoordinator _startupCoordinator;

  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    required LocalDbService dbService,
    required HydrationScheduleService scheduleService,
    required VibrationService vibrationService,
    required WidgetSyncService widgetSyncService,
    required WaterRepository waterRepo,
    DoseActionHandler? onDoseAction,
    RefillStockHandler? onRefillStock,
    bool? isTestOverride,
  }) {
    final isTestEnv = isTestOverride ?? RuntimePlatform.isTestEnvironment;
    final resolvedPlugin = plugin ??
        (isTestEnv
            ? _NoopNotificationsPlugin()
            : FlutterLocalNotificationsPlugin());
    this.plugin = resolvedPlugin;
    _bootstrap = NotificationBootstrap(
      plugin: resolvedPlugin,
      isTestOverride: isTestOverride,
    );
    _permissions = NotificationPermissionCoordinator(
      plugin: resolvedPlugin,
      bootstrap: _bootstrap,
    );
    _scheduler = AlarmScheduler(
      plugin: resolvedPlugin,
      dbService: dbService,
      scheduleService: scheduleService,
      vibrationService: vibrationService,
      bootstrap: _bootstrap,
      permissions: _permissions,
    );
    _responseHandler = AlarmResponseHandler(
      plugin: resolvedPlugin,
      dbService: dbService,
      vibrationService: vibrationService,
      widgetSyncService: widgetSyncService,
      waterRepo: waterRepo,
      scheduler: _scheduler,
      bootstrap: _bootstrap,
      onDoseAction: onDoseAction,
      onRefillStock: onRefillStock,
    );
    _startupCoordinator = StartupAlarmCoordinator(
      scheduler: _scheduler,
      bootstrap: _bootstrap,
    );

    _bootstrap.configureCallbacks(
      onForegroundResponse: _responseHandler.processNotificationResponse,
      onBackgroundResponse: notificationBackgroundResponse,
    );
  }

  Stream<NotificationNavigationRoute> get navigationStream =>
      _responseHandler.navigationStream;

  Future<void> init() => _bootstrap.ensureInitialized();

  NotificationNavigationRoute? consumePendingNavigation() =>
      _responseHandler.consumePendingNavigation();

  Future<NotificationNavigationRoute?> checkAppLaunchNavigation() =>
      _responseHandler.checkAppLaunchNavigation();

  Future<void> processNotificationResponse(NotificationResponse response) =>
      _responseHandler.processNotificationResponse(response);

  Future<bool> requestNotificationPermissions() =>
      _permissions.requestNotificationPermissions();

  Future<bool> areNotificationsGranted() => _permissions.areNotificationsGranted();

  Future<bool> canScheduleExactAlarms() => _permissions.canScheduleExactAlarms();

  Future<bool> requestExactAlarmPermission() =>
      _permissions.requestExactAlarmPermission();

  Future<bool> hasDndPolicyAccess() => _permissions.hasDndPolicyAccess();

  Future<bool> requestDndPolicyAccess() => _permissions.requestDndPolicyAccess();

  Future<bool> requestFullScreenIntentPermission() =>
      _permissions.requestFullScreenIntentPermission();

  Future<NotificationPermissionStatus> getPermissionStatus() =>
      _permissions.getPermissionStatus();

  @visibleForTesting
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
  }) =>
      _scheduler.createAlarmNotificationDetails(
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

  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
    bool isCritical = false,
    bool? soundEnabled,
  }) =>
      _scheduler.showImmediateAlert(
        id: id,
        title: title,
        body: body,
        isCritical: isCritical,
        soundEnabled: soundEnabled,
      );

  Future<void> showVaultNotification({
    required String title,
    required String body,
    int id = NotificationConstants.vaultNotificationId,
  }) =>
      _scheduler.showVaultNotification(title: title, body: body, id: id);

  Future<void> scheduleMedicineReminder(
    Medicine med, {
    bool? soundEnabled,
  }) =>
      _scheduler.scheduleMedicineReminder(med, soundEnabled: soundEnabled);

  Future<void> cancelMedicineReminder(String medId) =>
      _scheduler.cancelMedicineReminder(medId);

  Future<void> scheduleSnoozeAlert(
    Medicine med, {
    int minutes = 30,
    bool? soundEnabled,
  }) =>
      _scheduler.scheduleSnoozeAlert(
        med,
        minutes: minutes,
        soundEnabled: soundEnabled,
      );

  static int medicineFollowUpId(String medId, {int attempt = 1}) =>
      NotificationConstants.medicineFollowUpId(medId, attempt: attempt);

  Future<void> scheduleFollowUpReminders(
    Medicine med, {
    bool? soundEnabled,
    DateTime? referenceNow,
  }) =>
      _scheduler.scheduleFollowUpReminders(
        med,
        soundEnabled: soundEnabled,
        referenceNow: referenceNow,
      );

  Future<void> cancelFollowUpAlerts(String medId) =>
      _scheduler.cancelFollowUpAlerts(medId);

  Future<void> cancelSnoozeAlert(String medId) =>
      _scheduler.cancelSnoozeAlert(medId);

  Future<void> cancelLowStockAlert(String medId) =>
      _scheduler.cancelLowStockAlert(medId);

  Future<void> checkAndNotifyLowStock(List<Medicine> medicines) =>
      _scheduler.checkAndNotifyLowStock(medicines);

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
  }) =>
      _scheduler.scheduleWaterReminder(
        id: id,
        timeStr: timeStr,
        scheduledAt: scheduledAt,
        ml: ml,
        label: label,
        dailyTargetMl: dailyTargetMl,
        pauseAfterMealMinutes: pauseAfterMealMinutes,
        mealBufferNote: mealBufferNote,
        repeating: repeating,
        soundEnabled: soundEnabled,
      );

  Future<void> scheduleAllWaterCadence(
    UserSettings settings, [
    List<WaterLog>? todayLogs,
  ]) =>
      _scheduler.scheduleAllWaterCadence(settings, todayLogs);

  Future<void> scheduleWaterSnoozeAlert({
    int ml = 250,
    String label = 'water',
    int minutes = 15,
    bool? soundEnabled,
  }) =>
      _scheduler.scheduleWaterSnoozeAlert(
        ml: ml,
        label: label,
        minutes: minutes,
        soundEnabled: soundEnabled,
      );

  Future<void> cancelWaterSnoozeAlert() => _scheduler.cancelWaterSnoozeAlert();

  Future<void> scheduleInactivityNudge(
    int ml,
    int dailyTarget, {
    DateTime? scheduledFor,
    bool soundEnabled = true,
  }) =>
      _scheduler.scheduleInactivityNudge(
        ml,
        dailyTarget,
        scheduledFor: scheduledFor,
        soundEnabled: soundEnabled,
      );

  Future<void> cancelInactivityNudge() => _scheduler.cancelInactivityNudge();

  Future<void> syncOnLaunch({
    required UserSettings settings,
    required List<Medicine> medicines,
  }) =>
      _startupCoordinator.syncOnLaunch(
        settings: settings,
        medicines: medicines,
      );

  Future<void> rescheduleAll({
    required UserSettings settings,
    required List<Medicine> medicines,
  }) =>
      _startupCoordinator.rescheduleScheduledAlarms(
        settings: settings,
        medicines: medicines,
      );

  Future<void> cancelAll() => _scheduler.cancelAll();
}

/// Safe no-op plugin implementation used during headless Flutter tests when no spy plugin is injected.
class _NoopNotificationsPlugin implements FlutterLocalNotificationsPlugin {
  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async =>
      true;

  @override
  T? resolvePlatformSpecificImplementation<
          T extends FlutterLocalNotificationsPlatform>() =>
      null;

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async =>
      null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {}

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
  }) async {}

  @override
  Future<void> cancel({required int id, String? tag}) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelAllPendingNotifications() async {}

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async =>
      const [];

  @override
  Future<List<ActiveNotification>> getActiveNotifications() async => const [];

  @override
  Future<bool?> openAppNotificationSettings() async => false;

  @override
  Future<void> periodicallyShow({
    required int id,
    String? title,
    String? body,
    required RepeatInterval repeatInterval,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
  }) async {}

  @override
  Future<void> periodicallyShowWithDuration({
    required int id,
    String? title,
    String? body,
    required Duration repeatDurationInterval,
    required NotificationDetails notificationDetails,
    AndroidScheduleMode androidScheduleMode = AndroidScheduleMode.exact,
    String? payload,
  }) async {}
}
