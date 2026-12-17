import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../services/local_db_service.dart';
import '../services/backup_service.dart';
import 'medicine_repository.dart';

class SettingsRepository {
  final LocalDbService _dbService;
  final MedicineRepository _medicineRepo;

  SettingsRepository({
    LocalDbService? dbService,
    MedicineRepository? medicineRepo,
  })  : _dbService = dbService ?? LocalDbService.instance,
        _medicineRepo = medicineRepo ?? MedicineRepository(dbService: dbService ?? LocalDbService.instance);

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
  }) async {
    if (isCleanSlate) {
      await initializeCleanVault(settings);
    } else {
      await seedDemoRegimen(settings);
    }
    if (firstMedicine != null) {
      await _medicineRepo.addMedicine(firstMedicine);
    }
  }

  Future<String> exportBackup() => BackupService.instance.exportVault();

  Future<VaultExportDetails> exportBackupWithDetails() => BackupService.instance.exportVaultWithDetails();

  Future<BackupResult> restoreBackup(
    String jsonStr, {
    void Function(String step, double progress)? onProgress,
  }) =>
      BackupService.instance.restoreVault(jsonStr, onProgress: onProgress);

  Future<void> clearAll() => _dbService.clearAllData();

  Future<Map<String, dynamic>> getStorageStats() => _dbService.getStorageStats();
}
