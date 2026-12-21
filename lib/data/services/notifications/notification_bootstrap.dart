import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../../core/platform/runtime_platform.dart';
import 'notification_constants.dart';
export 'notification_constants.dart';

/// Initializes plugin settings, timezone database, and Android channels across mobile and desktop targets.
/// Never triggers runtime Activity permission dialogs so background isolates remain headless-safe.
class NotificationBootstrap {
  final FlutterLocalNotificationsPlugin _plugin;
  final bool? _isTestOverride;

  Future<void>? _initFuture;
  bool _isInitialized = false;
  DidReceiveNotificationResponseCallback? _onForegroundResponse;
  DidReceiveBackgroundNotificationResponseCallback? _onBackgroundResponse;

  NotificationBootstrap({
    required FlutterLocalNotificationsPlugin plugin,
    bool? isTestOverride,
  })  : _plugin = plugin,
        _isTestOverride = isTestOverride;

  bool get isInitialized => _isInitialized;
  bool get isTestEnvironment => _isTestOverride ?? RuntimePlatform.isTestEnvironment;

  void logNonTestError(String action, Object error) {
    if (kDebugMode && !isTestEnvironment) {
      debugPrint('NotificationService [$action]: $error');
    }
  }

  /// Registers foreground and background response callbacks used once plugin initializes.
  void configureCallbacks({
    DidReceiveNotificationResponseCallback? onForegroundResponse,
    DidReceiveBackgroundNotificationResponseCallback? onBackgroundResponse,
  }) {
    _onForegroundResponse = onForegroundResponse;
    _onBackgroundResponse = onBackgroundResponse;
  }

  /// Ensures timezone and notification channels are ready once across concurrent callers.
  Future<void> ensureInitialized() {
    if (_isInitialized) return Future<void>.value();
    final active = _initFuture;
    if (active != null) return active;

    final future = _performInit();
    _initFuture = future;
    return future.whenComplete(() {
      if (!_isInitialized) {
        _initFuture = null;
      }
    });
  }

  Future<void> _performInit() async {
    try {
      await _initTimezone();

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      final darwinCategories = _buildDarwinCategories();
      // Keep startup headless-safe: runtime permission prompts belong strictly in
      // NotificationPermissionCoordinator triggered by explicit user actions.
      final darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: darwinCategories,
      );
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open jal aushadhi',
      );
      const windowsSettings = WindowsInitializationSettings(
        appName: 'jal aushadhi',
        appUserModelId: 'Com.JalAushadhi.App',
        guid: 'a8d4f2c1-7b39-4e11-9c5d-2a6e8b1f0c3a',
      );

      final initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
        windows: windowsSettings,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _onForegroundResponse,
        onDidReceiveBackgroundNotificationResponse: _onBackgroundResponse,
      );

      await syncAndroidChannels();
      _isInitialized = true;
    } catch (e) {
      logNonTestError('ensureInitialized', e);
    }
  }

  /// Creates or updates Android notification channels without triggering Activity permission prompts.
  Future<void> syncAndroidChannels({bool? bypassDndOverride}) async {
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    final bypassDnd = bypassDndOverride ??
        ((await androidPlugin.hasNotificationPolicyAccess()) ?? false);

    await androidPlugin.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationConstants.channelId,
        NotificationConstants.channelName,
        description: NotificationConstants.channelDesc,
        importance: Importance.max,
        enableVibration: true,
        vibrationPattern: NotificationConstants.standardVibrationPattern,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await androidPlugin.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationConstants.criticalChannelId,
        NotificationConstants.criticalChannelName,
        description: NotificationConstants.criticalChannelDesc,
        importance: Importance.max,
        bypassDnd: bypassDnd,
        enableVibration: true,
        vibrationPattern: NotificationConstants.criticalVibrationPattern,
        playSound: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    await androidPlugin.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationConstants.silentChannelId,
        NotificationConstants.silentChannelName,
        description: NotificationConstants.silentChannelDesc,
        importance: Importance.high,
        enableVibration: true,
        vibrationPattern: NotificationConstants.standardVibrationPattern,
        playSound: false,
      ),
    );

    await androidPlugin.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationConstants.silentCriticalChannelId,
        NotificationConstants.silentCriticalChannelName,
        description: NotificationConstants.silentCriticalChannelDesc,
        importance: Importance.max,
        bypassDnd: bypassDnd,
        enableVibration: true,
        vibrationPattern: NotificationConstants.criticalVibrationPattern,
        playSound: false,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.refillChannelId,
        NotificationConstants.refillChannelName,
        description: NotificationConstants.refillChannelDesc,
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.vaultChannelId,
        NotificationConstants.vaultChannelName,
        description: NotificationConstants.vaultChannelDesc,
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.partnerMissedUrgentChannelId,
        NotificationConstants.partnerMissedUrgentChannelName,
        description: NotificationConstants.partnerMissedUrgentChannelDesc,
        importance: Importance.max,
        enableVibration: true,
        playSound: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.partnerMissedStandardChannelId,
        NotificationConstants.partnerMissedStandardChannelName,
        description: NotificationConstants.partnerMissedStandardChannelDesc,
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.partnerWaterAlertsChannelId,
        NotificationConstants.partnerWaterAlertsChannelName,
        description: NotificationConstants.partnerWaterAlertsChannelDesc,
        importance: Importance.defaultImportance,
        enableVibration: false,
        playSound: true,
      ),
    );

    await androidPlugin.createNotificationChannel(
      const AndroidNotificationChannel(
        NotificationConstants.partnerUpdatesEditsChannelId,
        NotificationConstants.partnerUpdatesEditsChannelName,
        description: NotificationConstants.partnerUpdatesEditsChannelDesc,
        importance: Importance.high,
        enableVibration: true,
        playSound: true,
      ),
    );
  }

  Future<void> _initTimezone() async {
    tz.initializeTimeZones();
    if (!kIsWeb && !isTestEnvironment) {
      try {
        final tzInfo = await FlutterTimezone.getLocalTimezone()
            .timeout(const Duration(milliseconds: 500));
        tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
        return;
      } on MissingPluginException {
        // Expected in unit tests running without native platform channels.
      } catch (e) {
        logNonTestError('getLocalTimezone', e);
      }
    }
    _setFallbackTimezone();
  }

  void _setFallbackTimezone() {
    try {
      final localOffset = DateTime.now().timeZoneOffset;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.currentTimeZone.offset == localOffset) {
          tz.setLocalLocation(loc);
          return;
        }
      }
      tz.setLocalLocation(tz.UTC);
    } catch (e) {
      logNonTestError('setFallbackTimezone', e);
    }
  }

  List<DarwinNotificationCategory> _buildDarwinCategories() {
    return <DarwinNotificationCategory>[
      DarwinNotificationCategory(
        'med_reminder_category',
        actions: <DarwinNotificationAction>[
          DarwinNotificationAction.plain('action_take', 'take'),
          DarwinNotificationAction.plain('action_snooze', 'snooze +30m'),
          DarwinNotificationAction.plain(
            'action_skip',
            'skip',
            options: <DarwinNotificationActionOption>{
              DarwinNotificationActionOption.destructive,
            },
          ),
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
  }
}
