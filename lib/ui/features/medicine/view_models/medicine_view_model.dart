import 'package:flutter/foundation.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../domain/models/medicine.dart';
import '../../../../domain/models/dose_log.dart';
import '../../../../data/services/notification_service.dart';

class MedicineViewModel extends ChangeNotifier {
  final MedicineRepository _medRepo;
  final NotificationService? _notificationService;

  MedicineViewModel({
    MedicineRepository? medRepo,
    NotificationService? notificationService,
  })  : _medRepo = medRepo ?? MedicineRepository(),
        _notificationService = notificationService;

  NotificationService get _notifications => _notificationService ?? NotificationService.instance;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  List<Medicine> _medicines = [];
  List<Medicine> get medicines => _medicines;

  List<DoseLog> _todayDoseLogs = [];
  List<DoseLog> get todayDoseLogs => _todayDoseLogs;

  Map<String, dynamic> _adherence = {'score': null, 'taken': 0, 'snoozed': 0, 'skipped': 0};
  Map<String, dynamic> get adherence => _adherence;

  List<Medicine> get lowStockMedicines => _medicines.where((m) => m.isLowStock).toList();

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  DoseLog? getTodayDoseStatus(String medicineId) {
    for (final log in _todayDoseLogs) {
      if (log.medicineId == medicineId) return log;
    }
    return null;
  }

  Future<void> loadMedicines() async {
    _isLoading = true;
    _safeNotify();

    try {
      _medicines = await _medRepo.getMedicines();
      _todayDoseLogs = await _medRepo.getTodayDoseLogs();
      _adherence = await _medRepo.getWeeklyAdherence();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> toggleDose(Medicine med, String action) async {
    await _medRepo.toggleDose(med, action);
    await loadMedicines();
  }

  Future<void> addMedicine(Medicine med) async {
    await _medRepo.addMedicine(med);
    if (med.isActive) {
      await _notifications.scheduleMedicineReminder(med);
    }
    await loadMedicines();
  }

  /// Updates an existing prescription and refreshes its local notification schedule.
  Future<void> updateMedicine(Medicine med) async {
    await _medRepo.updateMedicine(med);
    if (med.isActive) {
      await _notifications.scheduleMedicineReminder(med);
    } else {
      await _notifications.cancelMedicineReminder(med.id);
    }
    await loadMedicines();
  }

  Future<void> toggleActive(Medicine med) async {
    final updated = med.copyWith(isActive: !med.isActive);
    await _medRepo.updateMedicine(updated);
    if (updated.isActive) {
      await _notifications.scheduleMedicineReminder(updated);
    } else {
      await _notifications.cancelMedicineReminder(updated.id);
    }
    await loadMedicines();
  }

  Future<void> refill(Medicine med, int count) async {
    await _medRepo.refillStock(med, count);
    await loadMedicines();
  }

  Future<void> deleteMedicine(String id) async {
    await _medRepo.deleteMedicine(id);
    await _notifications.cancelMedicineReminder(id);
    await loadMedicines();
  }
}
