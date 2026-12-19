import '../../data/repositories/medicine_repository.dart';

/// Atomically reverts a logged medication dose while deduplicating concurrent taps for the same log ID.
class UndoDoseUseCase {
  final MedicineRepository _medRepo;
  final Set<String> _inFlightLogIds = <String>{};

  UndoDoseUseCase({required MedicineRepository medRepo}) : _medRepo = medRepo;

  bool isInFlight(String logId) => _inFlightLogIds.contains(logId);

  /// Deletes [logId] at most once concurrently, restoring stock only when DB deletion succeeds.
  Future<bool> execute(String logId) async {
    if (!_inFlightLogIds.add(logId)) {
      return false;
    }
    try {
      return await _medRepo.deleteDoseLog(logId);
    } finally {
      _inFlightLogIds.remove(logId);
    }
  }
}
