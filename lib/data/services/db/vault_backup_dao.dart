import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import '../../../core/constants/app_metadata.dart';
import '../../../domain/models/dose_log.dart';
import '../../../domain/models/medicine.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/models/water_log.dart';
import 'database_connection_manager.dart';
import 'settings_dao.dart';

/// Handles JSON vault serialization, atomic backup restore, and SQLite storage metrics.
class VaultBackupDao {
  const VaultBackupDao(this._connectionManager, this._settingsDao);

  final DatabaseConnectionManager _connectionManager;
  final SettingsDao _settingsDao;

  /// Serializes all local SQLite tables into pretty-printed backup JSON.
  Future<String> exportJsonBackup() async {
    final db = await _connectionManager.database;
    final meds = await db.query('medicines');
    final doseLogs = await db.query('dose_logs');
    final waterLogs = await db.query('water_logs');
    final settings = await db.query('user_settings');

    final payload = {
      'exportedAt': DateTime.now().toIso8601String(),
      'app': 'jal_aushadhi',
      'version': AppMetadata.version,
      'medicines': meds,
      'dose_logs': doseLogs,
      'water_logs': waterLogs,
      'user_settings': settings,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates and atomically replaces database tables from decoded backup JSON.
  Future<bool> restoreJsonBackup(String jsonStr) async {
    try {
      final decoded = json.decode(jsonStr);
      if (decoded is! Map<String, dynamic>) {
        return false;
      }

      const allowedKeys = {'medicines', 'dose_logs', 'water_logs', 'user_settings'};
      if (!decoded.keys.any(allowedKeys.contains)) {
        return false;
      }

      final medicines = decoded.containsKey('medicines')
          ? (decoded['medicines'] as List)
              .map((m) => Medicine.fromMap(Map<String, dynamic>.from(m as Map)))
              .toList()
          : null;
      final doseLogs = decoded.containsKey('dose_logs')
          ? (decoded['dose_logs'] as List)
              .map((dl) => DoseLog.fromMap(Map<String, dynamic>.from(dl as Map)))
              .toList()
          : null;
      final waterLogs = decoded.containsKey('water_logs')
          ? (decoded['water_logs'] as List)
              .map((wl) => WaterLog.fromMap(Map<String, dynamic>.from(wl as Map)))
              .toList()
          : null;
      final settingsList = decoded.containsKey('user_settings')
          ? (decoded['user_settings'] as List)
              .map((us) => UserSettings.fromMap(Map<String, dynamic>.from(us as Map)).copyWith(id: 1))
              .toList()
          : null;

      final db = await _connectionManager.database;
      UserSettings? restoredSettings;
      await db.transaction((txn) async {
        if (medicines != null) {
          await txn.delete('medicines');
          for (final m in medicines) {
            await txn.insert('medicines', m.toMap());
          }
        }
        if (doseLogs != null) {
          await txn.delete('dose_logs');
          for (final dl in doseLogs) {
            await txn.insert('dose_logs', dl.toMap());
          }
        }
        if (waterLogs != null) {
          await txn.delete('water_logs');
          for (final wl in waterLogs) {
            await txn.insert('water_logs', wl.toMap());
          }
        }
        if (settingsList != null) {
          restoredSettings = await _restoreSettingsRows(txn, settingsList);
        }
      });
      if (restoredSettings != null) {
        _settingsDao.updateCache(restoredSettings);
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('VaultBackupDao restore error: $e');
      }
      return false;
    }
  }

  /// Merges only missing rows from validated backup JSON without deleting existing records (Q16).
  Future<({int medicinesAdded, int doseLogsAdded, int waterLogsAdded})> mergeJsonBackup(
    String jsonStr,
  ) async {
    final decoded = json.decode(jsonStr) as Map<String, dynamic>;
    final medicines = decoded.containsKey('medicines')
        ? (decoded['medicines'] as List)
            .map((m) => Medicine.fromMap(Map<String, dynamic>.from(m as Map)))
            .toList()
        : const <Medicine>[];
    final doseLogs = decoded.containsKey('dose_logs')
        ? (decoded['dose_logs'] as List)
            .map((dl) => DoseLog.fromMap(Map<String, dynamic>.from(dl as Map)))
            .toList()
        : const <DoseLog>[];
    final waterLogs = decoded.containsKey('water_logs')
        ? (decoded['water_logs'] as List)
            .map((wl) => WaterLog.fromMap(Map<String, dynamic>.from(wl as Map)))
            .toList()
        : const <WaterLog>[];

    final db = await _connectionManager.database;
    var medsAdded = 0;
    var dosesAdded = 0;
    var waterAdded = 0;

    await db.transaction((txn) async {
      for (final m in medicines) {
        final existing = await txn.query('medicines', columns: ['id'], where: 'id = ?', whereArgs: [m.id]);
        if (existing.isEmpty) {
          await txn.insert('medicines', m.toMap());
          medsAdded += 1;
        }
      }
      for (final dl in doseLogs) {
        final existing = await txn.query('dose_logs', columns: ['id'], where: 'id = ?', whereArgs: [dl.id]);
        if (existing.isEmpty) {
          final medExists = await txn.query(
            'medicines',
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [dl.medicineId],
          );
          if (medExists.isNotEmpty) {
            await txn.insert('dose_logs', dl.toMap());
            dosesAdded += 1;
          }
        }
      }
      for (final wl in waterLogs) {
        final existing = await txn.query('water_logs', columns: ['id'], where: 'id = ?', whereArgs: [wl.id]);
        if (existing.isEmpty) {
          await txn.insert('water_logs', wl.toMap());
          waterAdded += 1;
        }
      }
    });

    return (
      medicinesAdded: medsAdded,
      doseLogsAdded: dosesAdded,
      waterLogsAdded: waterAdded,
    );
  }

  Future<UserSettings?> _restoreSettingsRows(
    Transaction txn,
    List<UserSettings> settingsList,
  ) async {
    if (settingsList.isNotEmpty) {
      await txn.delete('user_settings');
      final primarySettings = settingsList.first.copyWith(id: 1);
      final map = primarySettings.toMap()..['id'] = 1;
      await txn.insert('user_settings', map, conflictAlgorithm: ConflictAlgorithm.replace);
      return primarySettings;
    }
    final existing = await txn.query('user_settings', where: 'id = ?', whereArgs: [1]);
    if (existing.isEmpty) {
      const fallback = UserSettings(hasCompletedOnboarding: true);
      await txn.insert('user_settings', fallback.toMap()..['id'] = 1);
      return fallback;
    }
    return null;
  }

  /// Returns record counts and estimated SQLite storage footprint in bytes/KB.
  Future<Map<String, dynamic>> getStorageStats() async {
    final db = await _connectionManager.database;
    final medsCount =
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM medicines')) ?? 0;
    final dosesCount =
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM dose_logs')) ?? 0;
    final waterCount =
        Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM water_logs')) ?? 0;
    final totalRecords = medsCount + dosesCount + waterCount;

    final pageCount = Sqflite.firstIntValue(await db.rawQuery('PRAGMA page_count')) ?? 0;
    final pageSize = Sqflite.firstIntValue(await db.rawQuery('PRAGMA page_size')) ?? 0;
    final dbBytes = pageCount * pageSize;
    final estimatedKb = dbBytes > 0 ? (dbBytes / 1024).ceil() : 0;

    return {
      'totalRecords': totalRecords,
      'medsCount': medsCount,
      'dosesCount': dosesCount,
      'waterCount': waterCount,
      'dbBytes': dbBytes,
      'estimatedKb': estimatedKb,
    };
  }
}
