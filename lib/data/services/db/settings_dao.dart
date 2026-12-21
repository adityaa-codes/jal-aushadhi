import 'package:sqflite/sqflite.dart';
import '../../../domain/models/user_settings.dart';
import 'database_connection_manager.dart';
import 'demo_vault_seeder.dart';
import 'partner_dao.dart';
import 'sync_dao.dart';

/// Data access object for user preferences, vault initialization, and resets.
class SettingsDao {
  SettingsDao(
    this._connectionManager,
    this._seeder, {
    PartnerDao? partnerDao,
    SyncDao? syncDao,
  })  : _partnerDao = partnerDao,
        _syncDao = syncDao;

  final DatabaseConnectionManager _connectionManager;
  final DemoVaultSeeder _seeder;
  final PartnerDao? _partnerDao;
  final SyncDao? _syncDao;

  UserSettings? _cachedSettings;

  /// Latest loaded or saved user settings snapshot in memory.
  UserSettings? get cachedSettings => _cachedSettings;

  /// Updates or clears the in-memory settings cache when connection/backup state changes.
  void updateCache(UserSettings? settings) {
    _cachedSettings = settings;
  }

  /// Loads singleton row `id = 1` from `user_settings`, falling back to defaults if empty.
  Future<UserSettings> getUserSettings() async {
    final db = await _connectionManager.database;
    final maps = await db.query('user_settings', where: 'id = ?', whereArgs: [1]);
    if (maps.isNotEmpty) {
      final settings = UserSettings.fromMap(maps.first);
      _cachedSettings = settings;
      return settings;
    }
    const defaults = UserSettings();
    _cachedSettings = defaults;
    return defaults;
  }

  /// Persists singleton user preferences under `id = 1`.
  Future<void> saveUserSettings(UserSettings settings) async {
    final db = await _connectionManager.database;
    final normalized = settings.copyWith(id: 1);
    final map = normalized.toMap()..['id'] = 1;
    await db.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
    _cachedSettings = normalized;
  }

  /// Clears user tables and marks onboarding completed with [settings].
  Future<void> initializeCleanVault(UserSettings settings) async {
    final db = await _connectionManager.database;
    final updated = settings.copyWith(id: 1, hasCompletedOnboarding: true);
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      final map = updated.toMap()..['id'] = 1;
      await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    _cachedSettings = updated;
  }

  /// Replaces vault contents with starter demo regimen data and marks onboarding complete.
  Future<void> seedDemoRegimen([UserSettings? settings]) async {
    final db = await _connectionManager.database;
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      if (settings != null) {
        final updated = settings.copyWith(id: 1, hasCompletedOnboarding: true);
        final map = updated.toMap()..['id'] = 1;
        await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
        _cachedSettings = updated;
      } else {
        await txn.rawUpdate('UPDATE user_settings SET hasCompletedOnboarding = 1 WHERE id = 1');
        if (_cachedSettings != null) {
          _cachedSettings = _cachedSettings!.copyWith(hasCompletedOnboarding: true);
        }
      }
      await _seeder.seedDemoData(txn, DateTime.now());
    });
  }

  /// Purges all vault data (including sync and partner caches) and resets preferences.
  Future<void> clearAllData() async {
    final db = await _connectionManager.database;
    const cleanDefaults = UserSettings(hasCompletedOnboarding: false);
    await db.transaction((txn) async {
      await txn.delete('medicines');
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      await txn.delete('user_settings');
      await _partnerDao?.clearAllInTransaction(txn);
      await _syncDao?.clearAllInTransaction(txn);
      final map = cleanDefaults.toMap()..['id'] = 1;
      await txn.insert('user_settings', map);
    });
    _cachedSettings = cleanDefaults;
  }
}
