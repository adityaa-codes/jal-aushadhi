import '../../data/repositories/medicine_repository.dart';
import '../models/dose_log.dart';
import '../models/medicine.dart';

/// Executes medication dose intake, snooze, skip, batch window intake, and note updates.
class LogDoseUseCase {
  final MedicineRepository _medRepo;

  const LogDoseUseCase({required MedicineRepository medRepo}) : _medRepo = medRepo;

  Future<DoseLog?> toggleDose(
    Medicine med,
    String action, {
    int snoozeMinutes = 30,
    int? slotIndex,
    String? skipReason,
  }) =>
      _medRepo.toggleDose(
        med,
        action,
        snoozeMinutes: snoozeMinutes,
        slotIndex: slotIndex,
        skipReason: skipReason,
      );

  Future<void> takeDose(Medicine med) => _medRepo.takeDose(med);

  Future<List<String>> takeAllInWindow(List<Medicine> meds) =>
      _medRepo.takeMultipleDoses(meds);

  Future<void> snoozeDose(Medicine med, {int minutes = 30}) =>
      _medRepo.snoozeDose(med, minutes: minutes);

  Future<void> skipDose(Medicine med, {String? reason}) =>
      _medRepo.skipDose(med, reason: reason);

  Future<DoseLog?> updateDoseNote(String logId, String? note) =>
      _medRepo.updateDoseNote(logId, note);

  Future<int> getRecentSnoozeCount(
    String medId, {
    int days = 7,
    DateTime? referenceTime,
  }) =>
      _medRepo.getRecentSnoozeCount(
        medId,
        days: days,
        referenceTime: referenceTime,
      );
}
