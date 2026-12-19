import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'notification_bootstrap.dart';

/// Real OS notification, exact-alarm, DND policy, and full-screen intent grant states.
class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmsAllowed;
  final bool dndPolicyGranted;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsAllowed,
    required this.dndPolicyGranted,
  });
}

/// Owns explicit UI-triggered notification permission checks and OS grant requests.
class NotificationPermissionCoordinator {
  final FlutterLocalNotificationsPlugin _plugin;
  final NotificationBootstrap _bootstrap;

  NotificationPermissionCoordinator({
    required FlutterLocalNotificationsPlugin plugin,
    required NotificationBootstrap bootstrap,
  })  : _plugin = plugin,
        _bootstrap = bootstrap;

  /// Requests OS notification delivery permission from explicit UI actions.
  Future<bool> requestNotificationPermissions() async {
    try {
      await _bootstrap.ensureInitialized();
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final notifGranted = await androidPlugin.requestNotificationsPermission();
        return notifGranted ?? false;
      }

      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        final res = await iosPlugin.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return res ?? false;
      }

      final macOsPlugin = _plugin
          .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      if (macOsPlugin != null) {
        final res = await macOsPlugin.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return res ?? false;
      }

      return true;
    } catch (e) {
      _bootstrap.logNonTestError('requestNotificationPermissions', e);
      return false;
    }
  }

  /// Checks whether OS notification display is currently permitted.
  Future<bool> areNotificationsGranted() async {
    try {
      await _bootstrap
          .ensureInitialized()
          .timeout(const Duration(milliseconds: 250), onTimeout: () {});
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin
                .areNotificationsEnabled()
                .timeout(const Duration(milliseconds: 250), onTimeout: () => false)) ??
            false;
      }

      final iosPlugin = _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        final status = await iosPlugin.checkPermissions();
        return status?.isEnabled ?? false;
      }

      final macOsPlugin = _plugin
          .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      if (macOsPlugin != null) {
        final status = await macOsPlugin.checkPermissions();
        return status?.isEnabled ?? false;
      }

      return true;
    } catch (e) {
      _bootstrap.logNonTestError('areNotificationsGranted', e);
      return false;
    }
  }

  /// Checks whether Android exact alarm scheduling is granted (`true` on platforms without exact-alarm gates).
  Future<bool> canScheduleExactAlarms() async {
    try {
      await _bootstrap
          .ensureInitialized()
          .timeout(const Duration(milliseconds: 250), onTimeout: () {});
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin
                .canScheduleExactNotifications()
                .timeout(const Duration(milliseconds: 250), onTimeout: () => false)) ??
            false;
      }
      return true;
    } catch (e) {
      _bootstrap.logNonTestError('canScheduleExactAlarms', e);
      return false;
    }
  }

  /// Opens the Android exact alarm setting and returns the updated grant status.
  Future<bool> requestExactAlarmPermission() async {
    try {
      await _bootstrap.ensureInitialized();
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestExactAlarmsPermission();
        return (await androidPlugin.canScheduleExactNotifications()) ?? false;
      }
      return true;
    } catch (e) {
      _bootstrap.logNonTestError('requestExactAlarmPermission', e);
      return false;
    }
  }

  /// Checks whether Android Do Not Disturb policy bypass is granted for critical alerts.
  Future<bool> hasDndPolicyAccess() async {
    try {
      await _bootstrap
          .ensureInitialized()
          .timeout(const Duration(milliseconds: 250), onTimeout: () {});
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin.hasNotificationPolicyAccess()) ?? false;
      }
      return true;
    } catch (e) {
      _bootstrap.logNonTestError('hasDndPolicyAccess', e);
      return false;
    }
  }

  /// Requests Android Do Not Disturb policy bypass and upgrades critical channels when granted.
  Future<bool> requestDndPolicyAccess() async {
    try {
      await _bootstrap.ensureInitialized();
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final granted = (await androidPlugin.requestNotificationPolicyAccess()) ?? false;
        await _bootstrap.syncAndroidChannels(bypassDndOverride: granted);
        return granted;
      }
      return true;
    } catch (e) {
      _bootstrap.logNonTestError('requestDndPolicyAccess', e);
      return false;
    }
  }

  /// Requests Android 14+ full-screen intent permission for critical medicine alarms.
  Future<bool> requestFullScreenIntentPermission() async {
    try {
      await _bootstrap.ensureInitialized();
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        return (await androidPlugin.requestFullScreenIntentPermission()) ?? false;
      }
      return true;
    } catch (e) {
      _bootstrap.logNonTestError('requestFullScreenIntentPermission', e);
      return false;
    }
  }

  /// Returns an accurate combined permission snapshot for UI diagnostics.
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    final notifications = await areNotificationsGranted();
    final exactAlarms = await canScheduleExactAlarms();
    final dnd = await hasDndPolicyAccess();
    return NotificationPermissionStatus(
      notificationsGranted: notifications,
      exactAlarmsAllowed: exactAlarms,
      dndPolicyGranted: dnd,
    );
  }
}
