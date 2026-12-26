import '../../data/repositories/medicine_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/widget_sync_service.dart';
import '../models/user_settings.dart';
import '../utils/meal_anchor.dart';

/// Persists settings updates, keeps meal-anchored doses in sync, and reschedules affected alarms.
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
    final previous = await _settingsRepo.getSettings();
    final mealOrSleepChanged = previous.breakfastTime != newSettings.breakfastTime ||
        previous.lunchTime != newSettings.lunchTime ||
        previous.dinnerTime != newSettings.dinnerTime ||
        previous.sleepTime != newSettings.sleepTime;

    await _settingsRepo.saveSettings(newSettings);

    var anchoredUpdated = false;
    if (mealOrSleepChanged) {
      final meds = await _medRepo.getMedicines();
      for (final med in meds) {
        final anchor = MealAnchor.fromId(med.mealAnchor);
        if (anchor == null) continue;
        final resolvedTime = anchor.resolveTime(newSettings);
        if (resolvedTime != med.scheduledTime) {
          await _medRepo.updateMedicine(med.copyWith(scheduledTime: resolvedTime));
          anchoredUpdated = true;
        }
      }
    }

    if (rescheduleMedicines || anchoredUpdated) {
      final meds = await _medRepo.getMedicines();
      await _notifications.rescheduleAll(settings: newSettings, medicines: meds);
    } else {
      await _notifications.scheduleAllWaterCadence(newSettings);
    }
    await _widgetSync.syncWidgets();
  }
}
