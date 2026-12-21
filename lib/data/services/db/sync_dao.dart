import 'package:sqflite/sqflite.dart';
import '../../../domain/models/partner/sync_conflict.dart';
import '../../../domain/models/partner/sync_state.dart';
import 'database_connection_manager.dart';

/// Persists Online Mode state, outbound retry queue, conflicts, and redacted diagnostics.
class SyncDao {
  const SyncDao(this._connectionManager);

  static const int maxDiagnosticEntries = 200;

  final DatabaseConnectionManager _connectionManager;

  Future<SyncState> getSyncState() async {
    final db = await _connectionManager.database;
    final rows = await db.query('sync_state', where: 'id = ?', whereArgs: [1]);
    if (rows.isEmpty) return const SyncState();
    return SyncState.fromDbMap(rows.first);
  }

  Future<void> saveSyncState(SyncState state) async {
    final db = await _connectionManager.database;
    await db.insert(
      'sync_state',
      state.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Returns true when every local medicine row came untouched from `DemoVaultSeeder` (Q17).
  Future<bool> hasOnlySeedDemoData() async {
    final db = await _connectionManager.database;
    final totalMeds = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM medicines'),
        ) ??
        0;
    if (totalMeds == 0) return true;
    final nonDemoMeds = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM medicines WHERE isSeedDemo = 0'),
        ) ??
        0;
    return nonDemoMeds == 0;
  }

  /// Returns true when the user has custom non-demo local medicines or logs (Q17).
  Future<bool> hasCustomLocalData() async {
    final db = await _connectionManager.database;
    final nonDemoMeds = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM medicines WHERE isSeedDemo = 0'),
        ) ??
        0;
    if (nonDemoMeds > 0) return true;
    final totalMeds = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM medicines'),
        ) ??
        0;
    if (totalMeds > 0) {
      // Seeded demo vaults always start with isSeedDemo=1 on medicines; check if any were untouched.
      return false;
    }
    final waterCount = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM water_logs'),
        ) ??
        0;
    return waterCount > 0;
  }

  Future<void> clearSeedDemoData() async {
    final db = await _connectionManager.database;
    await db.transaction((txn) async {
      await txn.delete('medicines', where: 'isSeedDemo = 1');
      await txn.delete('water_logs');
    });
  }

  Future<void> enqueueOutbox(SyncOutboxItem item) async {
    final db = await _connectionManager.database;
    await db.insert(
      'sync_outbox',
      item.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SyncOutboxItem>> getDueOutboxItems(int nowMs, {int limit = 25}) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'sync_outbox',
      where: 'nextRetryMs <= ?',
      whereArgs: [nowMs],
      orderBy: 'createdAtMs ASC',
      limit: limit,
    );
    return rows.map(SyncOutboxItem.fromDbMap).toList();
  }

  Future<int> getOutboxCount() async {
    final db = await _connectionManager.database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM sync_outbox')) ?? 0;
  }

  Future<void> markOutboxFailed({
    required String id,
    required int attempts,
    required int nextRetryMs,
    required String error,
  }) async {
    final db = await _connectionManager.database;
    final truncated = error.length > 240 ? error.substring(0, 240) : error;
    await db.update(
      'sync_outbox',
      {
        'attempts': attempts,
        'nextRetryMs': nextRetryMs,
        'lastError': truncated,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteOutboxItem(String id) async {
    final db = await _connectionManager.database;
    await db.delete('sync_outbox', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteOutboxForOwner(String ownerUserId) async {
    final db = await _connectionManager.database;
    await db.delete('sync_outbox', where: 'ownerUserId = ?', whereArgs: [ownerUserId]);
  }

  Future<void> insertConflict(SyncConflict conflict) async {
    final db = await _connectionManager.database;
    await db.insert(
      'sync_conflicts',
      conflict.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<SyncConflict>> getOpenConflicts() async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'sync_conflicts',
      where: "status = 'open'",
      orderBy: 'createdAtMs DESC',
    );
    return rows.map(SyncConflict.fromDbMap).toList();
  }

  Future<void> resolveConflict(String id, String status) async {
    final db = await _connectionManager.database;
    await db.update(
      'sync_conflicts',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Appends a redacted sync diagnostic entry, capped at [maxDiagnosticEntries] rows.
  Future<void> appendDiagnostic({
    required String category,
    int? statusCode,
    required String summary,
    int? tsMs,
  }) async {
    final db = await _connectionManager.database;
    final safeSummary = summary.length > 160 ? summary.substring(0, 160) : summary;
    await db.insert('sync_diagnostic_log', {
      'tsMs': tsMs ?? DateTime.now().millisecondsSinceEpoch,
      'category': category.length > 40 ? category.substring(0, 40) : category,
      'statusCode': statusCode,
      'summary': safeSummary,
    });
    await db.rawDelete(
      '''
      DELETE FROM sync_diagnostic_log
      WHERE id NOT IN (
        SELECT id FROM sync_diagnostic_log ORDER BY id DESC LIMIT ?
      )
      ''',
      [maxDiagnosticEntries],
    );
  }

  Future<List<SyncDiagnosticEntry>> getDiagnostics({int limit = 100}) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'sync_diagnostic_log',
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.map(SyncDiagnosticEntry.fromDbMap).toList();
  }

  /// Clears all sync metadata tables inside an existing wipe transaction.
  Future<void> clearAllInTransaction(Transaction txn) async {
    await txn.delete('sync_outbox');
    await txn.delete('sync_conflicts');
    await txn.delete('sync_diagnostic_log');
    await txn.delete('sync_state');
    await txn.insert('sync_state', const SyncState().toDbMap());
  }
}
