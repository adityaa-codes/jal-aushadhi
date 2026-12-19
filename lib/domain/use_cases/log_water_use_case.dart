import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/water_repository.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/widget_sync_service.dart';
import '../models/user_settings.dart';
import '../models/water_log.dart';

/// Records or reverts hydration logs and keeps water cadence alarms and home widgets synchronized.
class LogWaterUseCase {
  final WaterRepository _waterRepo;
  final SettingsRepository _settingsRepo;
  final NotificationService _notifications;
  final WidgetSyncService _widgetSync;

  const LogWaterUseCase({
    required WaterRepository waterRepo,
    required SettingsRepository settingsRepo,
    required NotificationService notificationService,
    required WidgetSyncService widgetSyncService,
  })  : _waterRepo = waterRepo,
        _settingsRepo = settingsRepo,
        _notifications = notificationService,
        _widgetSync = widgetSyncService;

  Future<WaterLog?> logWater(
    int amountMl, {
    String mealContext = 'interval',
    DateTime? timestamp,
    UserSettings? cachedSettings,
  }) async {
    final log = await _waterRepo.logWater(
      amountMl,
      mealContext: mealContext,
      timestamp: timestamp,
    );
    if (log == null) return null;

    final settings = cachedSettings ?? await _settingsRepo.getSettings();
    final todayLogs = await _waterRepo.getTodayLogs();
    await _notifications.scheduleAllWaterCadence(settings, todayLogs);
    await _widgetSync.syncWidgets();
    return log;
  }

  Future<void> deleteWaterLog(
    String logId, {
    UserSettings? cachedSettings,
  }) async {
    await _waterRepo.deleteWaterLog(logId);
    final settings = cachedSettings ?? await _settingsRepo.getSettings();
    final todayLogs = await _waterRepo.getTodayLogs();
    await _notifications.scheduleAllWaterCadence(settings, todayLogs);
    await _widgetSync.syncWidgets();
  }
}
