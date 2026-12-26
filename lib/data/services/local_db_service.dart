import 'package:sqflite/sqflite.dart';
import '../../domain/models/dose_log.dart';
import '../../domain/models/medicine.dart';
import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';
import 'db/database_connection_manager.dart';
import 'db/database_schema_migrator.dart';
import 'db/demo_vault_seeder.dart';
import 'db/dose_log_dao.dart';
import 'db/medicine_dao.dart';
import 'db/partner_dao.dart';
import 'db/settings_dao.dart';
import 'db/sync_dao.dart';
import 'db/vault_backup_dao.dart';
import 'db/water_log_dao.dart';

/// Coordinated entry point composing SQLite lifecycle and modular DAOs.
class LocalDbService {
  LocalDbService._internal({
    required this.connectionManager,
    required this.migrator,
    required this.seeder,
    required this.medicines,
    required this.doseLogs,
    required this.waterLogs,
    required this.settings,
    required this.backup,
    required this.syncDao,
    required this.partnerDao,
  }) {
    connectionManager.onResetState = () => settings.updateCache(null);
  }

  /// Creates a [LocalDbService] wired cleanly around optional [dbPathOverride].
  factory LocalDbService({String? dbPathOverride}) {
    const seeder = DemoVaultSeeder();
    late final SettingsDao settingsDao;
    final migrator = DatabaseSchemaMigrator(
      seeder: seeder,
      onSchemaCreated: () =>
          settingsDao.updateCache(const UserSettings(hasCompletedOnboarding: false)),
    );
    final connectionManager = DatabaseConnectionManager(
      dbPathOverride: dbPathOverride,
      migrator: migrator,
    );
    final syncDao = SyncDao(connectionManager);
    final partnerDao = PartnerDao(connectionManager);
    settingsDao = SettingsDao(
      connectionManager,
      seeder,
      partnerDao: partnerDao,
      syncDao: syncDao,
    );
    return LocalDbService._internal(
      connectionManager: connectionManager,
      migrator: migrator,
      seeder: seeder,
      medicines: MedicineDao(connectionManager),
      doseLogs: DoseLogDao(connectionManager),
      waterLogs: WaterLogDao(connectionManager),
      settings: settingsDao,
      backup: VaultBackupDao(connectionManager, settingsDao),
      syncDao: syncDao,
      partnerDao: partnerDao,
    );
  }

  static LocalDbService instance = LocalDbService();
  static const int databaseVersion = DatabaseSchemaMigrator.databaseVersion;

  final DatabaseConnectionManager connectionManager;
  final DatabaseSchemaMigrator migrator;
  final DemoVaultSeeder seeder;
  final MedicineDao medicines;
  final DoseLogDao doseLogs;
  final WaterLogDao waterLogs;
  final SettingsDao settings;
  final VaultBackupDao backup;
  final SyncDao syncDao;
  final PartnerDao partnerDao;

  /// Initializes `sqflite_common_ffi` at most once on native desktop hosts.
  static void ensureDesktopSqliteInitialized() {
    DatabaseConnectionManager.ensureDesktopSqliteInitialized();
  }

  String? get dbPathOverride => connectionManager.dbPathOverride;
  set dbPathOverride(String? value) => connectionManager.dbPathOverride = value;

  UserSettings? get cachedSettings => settings.cachedSettings;

  Future<Database> get database => connectionManager.database;

  Future<void> closeDatabase() => connectionManager.closeDatabase();

  void resetForTest({String? customPath}) =>
      connectionManager.resetForTest(customPath: customPath);

  Future<List<Medicine>> getMedicines() => medicines.getMedicines();

  Future<void> insertMedicine(Medicine medicine) =>
      medicines.insertMedicine(medicine);

  Future<void> updateMedicine(Medicine medicine) =>
      medicines.updateMedicine(medicine);

  Future<void> deleteMedicine(String id) => medicines.deleteMedicine(id);

  Future<({String effect, DoseLog? activeLog, Medicine? updatedMed, bool triggeredLowStock})>
      mutateDoseToggleTransaction({
    required Medicine med,
    required String targetAction,
    required int snoozeMinutes,
    required String newLogId,
    required DateTime now,
    int? slotIndex,
    String? skipReason,
  }) =>
          doseLogs.mutateDoseToggleTransaction(
            med: med,
            targetAction: targetAction,
            snoozeMinutes: snoozeMinutes,
            newLogId: newLogId,
            now: now,
            slotIndex: slotIndex,
            skipReason: skipReason,
          );

  Future<({Medicine? updatedMed, bool triggeredLowStock})>
      insertDoseWithStockTransaction(DoseLog log) =>
          doseLogs.insertDoseWithStockTransaction(log);

  Future<({String? medicineId, String? action, Medicine? updatedMed, bool wasDeleted})>
      deleteDoseLogAndRestoreStockTransaction(String logId) =>
          doseLogs.deleteDoseLogAndRestoreStockTransaction(logId);

  Future<Medicine?> refillMedicineStockTransaction(
    String medId,
    int addedPills,
  ) =>
      doseLogs.refillMedicineStockTransaction(medId, addedPills);

  Future<DoseLog?> updateDoseLogNote(String logId, String? note) =>
      doseLogs.updateDoseLogNote(logId, note);

  Future<int> getRecentSnoozeCount(
    String medicineId, {
    int days = 7,
    DateTime? referenceTime,
  }) =>
      doseLogs.getRecentSnoozeCount(
        medicineId,
        days: days,
        referenceTime: referenceTime,
      );

  Future<List<DoseLog>> getDoseLogs({DateTime? date}) =>
      doseLogs.getDoseLogs(date: date);

  Future<List<WaterLog>> getWaterLogsForDate(DateTime date) =>
      waterLogs.getWaterLogsForDate(date);

  Future<List<WaterLog>> getWaterLogsBetween(DateTime start, DateTime end) =>
      waterLogs.getWaterLogsBetween(start, end);

  Future<void> insertWaterLog(WaterLog log) => waterLogs.insertWaterLog(log);

  Future<void> deleteWaterLog(String id) => waterLogs.deleteWaterLog(id);

  Future<List<WaterLog>> getAllWaterLogs() => waterLogs.getAllWaterLogs();

  Future<UserSettings> getUserSettings() => settings.getUserSettings();

  Future<void> saveUserSettings(UserSettings nextSettings) =>
      settings.saveUserSettings(nextSettings);

  Future<void> initializeCleanVault(UserSettings nextSettings) =>
      settings.initializeCleanVault(nextSettings);

  Future<void> seedDemoRegimen([UserSettings? nextSettings]) =>
      settings.seedDemoRegimen(nextSettings);

  Future<String> exportJsonBackup() => backup.exportJsonBackup();

  Future<bool> restoreJsonBackup(String jsonStr) =>
      backup.restoreJsonBackup(jsonStr);

  Future<({int medicinesAdded, int doseLogsAdded, int waterLogsAdded})> mergeJsonBackup(
    String jsonStr,
  ) =>
      backup.mergeJsonBackup(jsonStr);

  Future<void> clearAllData() => settings.clearAllData();

  Future<Map<String, dynamic>> getStorageStats() => backup.getStorageStats();
}
