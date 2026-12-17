import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../services/local_db_service.dart';
import '../services/backup_service.dart';
import 'medicine_repository.dart';

class SettingsRepository {
  final LocalDbService _dbService;
  final MedicineRepository _medicineRepo;
  final BackupService? _backupService;

  SettingsRepository({
    LocalDbService? dbService,
    MedicineRepository? medicineRepo,
    BackupService? backupService,
  })  : _dbService = dbService ?? LocalDbService.instance,
        _medicineRepo = medicineRepo ?? MedicineRepository(dbService: dbService ?? LocalDbService.instance),
        _backupService = backupService;

  BackupService get _backup => _backupService ?? BackupService.instance;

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
