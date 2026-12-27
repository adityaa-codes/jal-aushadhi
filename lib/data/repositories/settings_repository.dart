import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../services/local_db_service.dart';
import '../services/backup_service.dart';
import 'medicine_repository.dart';

class SettingsRepository {
  final LocalDbService _dbService;
  final MedicineRepository _medicineRepo;
  final BackupService _backup;

  SettingsRepository({
    required LocalDbService dbService,
    required MedicineRepository medicineRepo,
    required BackupService backupService,
  })  : _dbService = dbService,
        _medicineRepo = medicineRepo,
        _backup = backupService;

  Future<UserSettings> getSettings() => _dbService.getUserSettings();

  Future<void> saveSettings(UserSettings settings) => _dbService.saveUserSettings(settings);

  Future<void> initializeCleanVault(UserSettings settings) =>
      _dbService.initializeCleanVault(settings);

  Future<void> seedDemoRegimen(UserSettings settings) =>
      _dbService.seedDemoRegimen(settings);

  Future<void> completeOnboarding(
    UserSettings settings, {
    required bool isCleanSlate,
    Medicine? firstMedicine,
    List<Medicine> initialMedicines = const [],
  }) async {
    if (isCleanSlate) {
      await initializeCleanVault(settings);
    } else {
      await seedDemoRegimen(settings);
    }
    final seenIds = <String>{};
    if (firstMedicine != null && seenIds.add(firstMedicine.id)) {
      await _medicineRepo.addMedicine(firstMedicine);
    }
    for (final med in initialMedicines) {
      if (seenIds.add(med.id)) {
        await _medicineRepo.addMedicine(med);
      }
    }
  }

  Future<String> exportBackup() => _backup.exportVault();

  Future<VaultExportDetails> exportBackupWithDetails() => _backup.exportVaultWithDetails();

  Future<BackupResult> restoreBackup(
    String jsonStr, {
    void Function(String step, double progress)? onProgress,
  }) =>
      _backup.restoreVault(jsonStr, onProgress: onProgress);

  Future<void> clearAll() => _dbService.clearAllData();

  Future<Map<String, dynamic>> getStorageStats() => _dbService.getStorageStats();
}
