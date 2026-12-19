import '../../data/repositories/medicine_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/widget_sync_service.dart';
import '../models/user_settings.dart';

/// Persists settings updates and reschedules affected water and medication alarms consistently.
class UpdateSettingsUseCase {
  final SettingsRepository _settingsRepo;
  final MedicineRepository _medRepo;
  final NotificationService _notifications;
  final WidgetSyncService _widgetSync;

  const UpdateSettingsUseCase({
    required SettingsRepository settingsRepo,
    required MedicineRepository medRepo,
    required NotificationService notificationService,
    required WidgetSyncService widgetSyncService,
  })  : _settingsRepo = settingsRepo,
        _medRepo = medRepo,
        _notifications = notificationService,
        _widgetSync = widgetSyncService;

  Future<void> execute(
    UserSettings newSettings, {
    bool rescheduleMedicines = false,
  }) async {
    await _settingsRepo.saveSettings(newSettings);
    if (rescheduleMedicines) {
      final meds = await _medRepo.getMedicines();
      await _notifications.rescheduleAll(settings: newSettings, medicines: meds);
    } else {
      await _notifications.scheduleAllWaterCadence(newSettings);
    }
    await _widgetSync.syncWidgets();
  }
}
