import '../../data/repositories/medicine_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/notification_service.dart';
import '../models/medicine.dart';

/// Manages medication CRUD, inventory refills, reminder scheduling, and low-stock alert sync.
class ManageMedicineUseCase {
  final MedicineRepository _medRepo;
  final SettingsRepository _settingsRepo;
  final NotificationService _notifications;

  const ManageMedicineUseCase({
    required MedicineRepository medRepo,
    required SettingsRepository settingsRepo,
    required NotificationService notificationService,
  })  : _medRepo = medRepo,
        _settingsRepo = settingsRepo,
        _notifications = notificationService;

  Future<void> addMedicine(Medicine med, {bool? soundEnabled}) async {
    await _medRepo.addMedicine(med);
    if (med.isActive && !med.isAsNeeded) {
      final sound = soundEnabled ?? (await _settingsRepo.getSettings()).soundEnabled;
      await _notifications.scheduleMedicineReminder(med, soundEnabled: sound);
    }
    if (med.isActive && med.isLowStock) {
      await _notifications.checkAndNotifyLowStock([med]);
    }
  }

  Future<void> updateMedicine(Medicine med, {bool? soundEnabled}) async {
    await _medRepo.updateMedicine(med);
    if (med.isActive && !med.isAsNeeded) {
      final sound = soundEnabled ?? (await _settingsRepo.getSettings()).soundEnabled;
      await _notifications.scheduleMedicineReminder(med, soundEnabled: sound);
    } else {
      await _notifications.cancelMedicineReminder(med.id);
    }

    if (!med.isActive || !med.isLowStock) {
      await _notifications.cancelLowStockAlert(med.id);
    } else {
      await _notifications.checkAndNotifyLowStock([med]);
    }
  }

  Future<void> toggleActive(Medicine med, {bool? soundEnabled}) =>
      updateMedicine(med.copyWith(isActive: !med.isActive), soundEnabled: soundEnabled);

  Future<Medicine?> refillStock(Medicine med, int addedPills) async {
    final updated = await _medRepo.refillStock(med, addedPills);
    if (updated != null && !updated.isLowStock) {
      await _notifications.cancelLowStockAlert(updated.id);
    }
    return updated;
  }

  Future<void> deleteMedicine(String id) async {
    await _notifications.cancelMedicineReminder(id);
    await _notifications.cancelSnoozeAlert(id);
    await _notifications.cancelLowStockAlert(id);
    await _medRepo.deleteMedicine(id);
  }
}
