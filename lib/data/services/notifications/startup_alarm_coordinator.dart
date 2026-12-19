import '../../../domain/models/medicine.dart';
import '../../../domain/models/user_settings.dart';
import 'alarm_scheduler.dart';
import 'notification_bootstrap.dart';

/// Coordinates launch and settings-driven alarm synchronization without wiping active snoozes or refill warnings.
class StartupAlarmCoordinator {
  final AlarmScheduler _scheduler;
  final NotificationBootstrap _bootstrap;

  Future<void> _syncChain = Future<void>.value();

  StartupAlarmCoordinator({
    required AlarmScheduler scheduler,
    required NotificationBootstrap bootstrap,
  })  : _scheduler = scheduler,
        _bootstrap = bootstrap;

  /// Synchronizes alarms on app launch, skipping seeded demo alarms until onboarding completes.
  Future<void> syncOnLaunch({
    required UserSettings settings,
    required List<Medicine> medicines,
  }) {
    if (!settings.hasCompletedOnboarding || !settings.autoRescheduleOnBoot) {
      return Future<void>.value();
    }
    return rescheduleScheduledAlarms(settings: settings, medicines: medicines);
  }

  /// Serially updates water and active medicine alarms while preserving snooze and refill notifications.
  Future<void> rescheduleScheduledAlarms({
    required UserSettings settings,
    required List<Medicine> medicines,
  }) {
    final next = _syncChain.then((_) => _performReschedule(settings, medicines));
    _syncChain = next.catchError((Object _) {});
    return next;
  }

  Future<void> _performReschedule(
    UserSettings settings,
    List<Medicine> medicines,
  ) async {
    await _bootstrap.ensureInitialized();
    await _scheduler.scheduleAllWaterCadence(settings);
    for (final med in medicines) {
      if (med.isActive && !med.isAsNeeded) {
        await _scheduler.scheduleMedicineReminder(
          med,
          soundEnabled: settings.soundEnabled,
        );
      } else {
        await _scheduler.cancelMedicineReminder(
          med.id,
          cancelSnoozeAndLowStock: false,
        );
      }
    }
    await _scheduler.checkAndNotifyLowStock(medicines);
  }
}
