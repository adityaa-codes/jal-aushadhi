import '../../data/repositories/medicine_repository.dart';
import '../models/medicine.dart';

/// Executes medication dose intake, snooze, skip, and multi-dose toggle operations.
class LogDoseUseCase {
  final MedicineRepository _medRepo;

  const LogDoseUseCase({required MedicineRepository medRepo}) : _medRepo = medRepo;

  Future<void> toggleDose(
    Medicine med,
    String action, {
    int snoozeMinutes = 15,
    int? slotIndex,
  }) =>
      _medRepo.toggleDose(
        med,
        action,
        snoozeMinutes: snoozeMinutes,
        slotIndex: slotIndex,
      );

  Future<void> takeDose(Medicine med) => _medRepo.takeDose(med);

  Future<void> snoozeDose(Medicine med, {int minutes = 15}) =>
      _medRepo.snoozeDose(med, minutes: minutes);

  Future<void> skipDose(Medicine med, {String? reason}) =>
      _medRepo.skipDose(med, reason: reason);
}
