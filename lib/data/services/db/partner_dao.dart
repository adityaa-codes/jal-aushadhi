import 'package:sqflite/sqflite.dart';
import '../../../domain/models/partner/change_proposal.dart';
import '../../../domain/models/partner/hydration_profile.dart';
import '../../../domain/models/partner/partner_alert.dart';
import '../../../domain/models/partner/partner_link.dart';
import 'database_connection_manager.dart';

/// Persists isolated partner mirror caches, links, proposals, and alert inbox rows.
class PartnerDao {
  const PartnerDao(this._connectionManager);

  static const int maxCachedAlerts = 300;
  static const int logRetentionMs = 548 * 24 * 60 * 60 * 1000;

  final DatabaseConnectionManager _connectionManager;

  Future<void> upsertLinks(List<PartnerLink> links) async {
    final db = await _connectionManager.database;
    await db.transaction((txn) async {
      for (final link in links) {
        await txn.insert(
          'partner_links',
          link.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<List<PartnerLink>> getLinks() async {
    final db = await _connectionManager.database;
    final rows = await db.query('partner_links', orderBy: 'updatedAtMs DESC');
    return rows.map(PartnerLink.fromDbMap).toList();
  }

  Future<List<PartnerLink>> getActiveIncomingLinks() async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'partner_links',
      where: "status = 'active' AND direction = 'incoming_partner'",
      orderBy: 'updatedAtMs DESC',
    );
    return rows.map(PartnerLink.fromDbMap).toList();
  }

  Future<PartnerLink?> findLinkForOwner(String ownerUserId) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'partner_links',
      where: "ownerUserId = ? AND direction = 'incoming_partner'",
      whereArgs: [ownerUserId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return PartnerLink.fromDbMap(rows.first);
  }

  /// Removes a revoked link and cascades all cached partner regimen/log rows.
  Future<void> revokeLinkLocally(String linkId) async {
    final db = await _connectionManager.database;
    await db.delete('partner_links', where: 'id = ?', whereArgs: [linkId]);
  }

  Future<void> revokeLinksForOwner(String ownerUserId) async {
    final db = await _connectionManager.database;
    await db.delete(
      'partner_links',
      where: "ownerUserId = ? AND direction = 'incoming_partner'",
      whereArgs: [ownerUserId],
    );
  }

  /// Atomically upserts a delta pull batch into isolated `partner_cache_*` tables.
  Future<void> applyPartnerSyncBatch({
    required String linkId,
    required String ownerUserId,
    required int nextRev,
    required List<Map<String, dynamic>> medicines,
    required List<Map<String, dynamic>> doseLogs,
    required List<Map<String, dynamic>> waterLogs,
    required Map<String, dynamic>? hydrationProfile,
    required List<Map<String, dynamic>> proposals,
    int? nowMs,
  }) async {
    final db = await _connectionManager.database;
    final cutoffMs = (nowMs ?? DateTime.now().millisecondsSinceEpoch) - logRetentionMs;

    await db.transaction((txn) async {
      for (final m in medicines) {
        await txn.insert(
          'partner_cache_medicines',
          {
            'ownerUserId': ownerUserId,
            'id': m['id'],
            'linkId': linkId,
            'name': m['name'],
            'dosage': m['dosage'],
            'unit': m['unit'],
            'format': m['format'],
            'scheduledTime': m['scheduled_time'] ?? m['scheduledTime'],
            'foodTiming': m['food_timing'] ?? m['foodTiming'],
            'frequency': m['frequency'],
            'currentStock': m['current_stock'] ?? m['currentStock'],
            'refillThreshold': m['refill_threshold'] ?? m['refillThreshold'],
            'totalQuantity': m['total_quantity'] ?? m['totalQuantity'],
            'isActive': m['is_active'] ?? m['isActive'],
            'isCritical': m['is_critical'] ?? m['isCritical'] ?? 0,
            'instructions': m['instructions'] ?? '',
            'createdAtMs': m['created_at_ms'] ?? m['createdAtMs'] ?? 0,
            'updatedAtMs': m['updated_at_ms'] ?? m['updatedAtMs'] ?? 0,
            'deletedAtMs': m['deleted_at_ms'] ?? m['deletedAtMs'],
            'serverRev': m['server_rev'] ?? m['serverRev'] ?? 0,
            'lastModifiedByUserId':
                m['last_modified_by_user_id'] ?? m['lastModifiedByUserId'] ?? ownerUserId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final dl in doseLogs) {
        await txn.insert(
          'partner_cache_dose_logs',
          {
            'ownerUserId': ownerUserId,
            'id': dl['id'],
            'linkId': linkId,
            'medicineId': dl['medicine_id'] ?? dl['medicineId'],
            'medicineName': dl['medicine_name'] ?? dl['medicineName'],
            'dosage': dl['dosage'],
            'unit': dl['unit'],
            'action': dl['action'],
            'scheduledSlotMs': dl['scheduled_slot_ms'] ?? dl['scheduledSlotMs'],
            'timestampMs': dl['timestamp_ms'] ?? dl['timestampMs'],
            'notes': dl['notes'],
            'loggedByUserId': dl['logged_by_user_id'] ?? dl['loggedByUserId'] ?? ownerUserId,
            'stockDelta': dl['stock_delta'] ?? dl['stockDelta'] ?? 0,
            'serverRev': dl['server_rev'] ?? dl['serverRev'] ?? 0,
            'createdAtMs': dl['created_at_ms'] ?? dl['createdAtMs'] ?? 0,
            'deletedAtMs': dl['deleted_at_ms'] ?? dl['deletedAtMs'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final wl in waterLogs) {
        await txn.insert(
          'partner_cache_water_logs',
          {
            'ownerUserId': ownerUserId,
            'id': wl['id'],
            'linkId': linkId,
            'amountMl': wl['amount_ml'] ?? wl['amountMl'],
            'timestampMs': wl['timestamp_ms'] ?? wl['timestampMs'],
            'mealContext': wl['meal_context'] ?? wl['mealContext'],
            'loggedByUserId': wl['logged_by_user_id'] ?? wl['loggedByUserId'] ?? ownerUserId,
            'serverRev': wl['server_rev'] ?? wl['serverRev'] ?? 0,
            'createdAtMs': wl['created_at_ms'] ?? wl['createdAtMs'] ?? 0,
            'deletedAtMs': wl['deleted_at_ms'] ?? wl['deletedAtMs'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      if (hydrationProfile != null) {
        final hp = HydrationProfile.fromDbOrApiMap(hydrationProfile);
        await txn.insert(
          'partner_cache_hydration_profiles',
          hp.toDbMap(linkId: linkId),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final p in proposals) {
        final proposal = ChangeProposal.fromDbOrApiMap(p);
        await txn.insert(
          'partner_proposals',
          proposal.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.update(
        'partner_links',
        {'lastCursorRev': nextRev},
        where: 'id = ?',
        whereArgs: [linkId],
      );

      // Keep local partner caches bounded to 18 months rolling.
      await txn.delete(
        'partner_cache_dose_logs',
        where: 'ownerUserId = ? AND createdAtMs < ?',
        whereArgs: [ownerUserId, cutoffMs],
      );
      await txn.delete(
        'partner_cache_water_logs',
        where: 'ownerUserId = ? AND createdAtMs < ?',
        whereArgs: [ownerUserId, cutoffMs],
      );
    });
  }

  Future<List<Map<String, dynamic>>> getPartnerMedicines(String ownerUserId) async {
    final db = await _connectionManager.database;
    return db.query(
      'partner_cache_medicines',
      where: 'ownerUserId = ? AND deletedAtMs IS NULL',
      whereArgs: [ownerUserId],
      orderBy: 'scheduledTime ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getPartnerDoseLogs(
    String ownerUserId, {
    int? fromMs,
    int? toMs,
  }) async {
    final db = await _connectionManager.database;
    if (fromMs != null && toMs != null) {
      return db.query(
        'partner_cache_dose_logs',
        where: 'ownerUserId = ? AND deletedAtMs IS NULL AND timestampMs >= ? AND timestampMs < ?',
        whereArgs: [ownerUserId, fromMs, toMs],
        orderBy: 'timestampMs DESC',
      );
    }
    return db.query(
      'partner_cache_dose_logs',
      where: 'ownerUserId = ? AND deletedAtMs IS NULL',
      whereArgs: [ownerUserId],
      orderBy: 'timestampMs DESC',
      limit: 500,
    );
  }

  Future<List<Map<String, dynamic>>> getPartnerWaterLogs(
    String ownerUserId, {
    int? fromMs,
    int? toMs,
  }) async {
    final db = await _connectionManager.database;
    if (fromMs != null && toMs != null) {
      return db.query(
        'partner_cache_water_logs',
        where: 'ownerUserId = ? AND deletedAtMs IS NULL AND timestampMs >= ? AND timestampMs < ?',
        whereArgs: [ownerUserId, fromMs, toMs],
        orderBy: 'timestampMs DESC',
      );
    }
    return db.query(
      'partner_cache_water_logs',
      where: 'ownerUserId = ? AND deletedAtMs IS NULL',
      whereArgs: [ownerUserId],
      orderBy: 'timestampMs DESC',
      limit: 500,
    );
  }

  Future<HydrationProfile?> getPartnerHydrationProfile(String ownerUserId) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'partner_cache_hydration_profiles',
      where: 'ownerUserId = ?',
      whereArgs: [ownerUserId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return HydrationProfile.fromDbOrApiMap(rows.first);
  }

  Future<List<ChangeProposal>> getProposalsForOwner(String ownerUserId) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'partner_proposals',
      where: 'ownerUserId = ?',
      whereArgs: [ownerUserId],
      orderBy: 'createdAtMs DESC',
    );
    return rows.map(ChangeProposal.fromDbOrApiMap).toList();
  }

  Future<void> upsertAlerts(List<PartnerAlert> alerts) async {
    final db = await _connectionManager.database;
    await db.transaction((txn) async {
      for (final a in alerts) {
        await txn.insert(
          'partner_alerts',
          a.toDbMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.rawDelete(
        '''
        DELETE FROM partner_alerts
        WHERE id NOT IN (
          SELECT id FROM partner_alerts ORDER BY createdAtMs DESC LIMIT ?
        )
        ''',
        [maxCachedAlerts],
      );
    });
  }

  Future<List<PartnerAlert>> getAlerts({int limit = 100}) async {
    final db = await _connectionManager.database;
    final rows = await db.query(
      'partner_alerts',
      orderBy: 'createdAtMs DESC',
      limit: limit,
    );
    return rows.map(PartnerAlert.fromDbOrApiMap).toList();
  }

  Future<void> markAlertRead(String alertId, int readAtMs) async {
    final db = await _connectionManager.database;
    await db.update(
      'partner_alerts',
      {'readAtMs': readAtMs},
      where: 'id = ?',
      whereArgs: [alertId],
    );
  }

  /// Clears all partner mirror and alert tables inside an existing wipe transaction.
  Future<void> clearAllInTransaction(Transaction txn) async {
    await txn.delete('partner_cache_medicines');
    await txn.delete('partner_cache_dose_logs');
    await txn.delete('partner_cache_water_logs');
    await txn.delete('partner_cache_hydration_profiles');
    await txn.delete('partner_proposals');
    await txn.delete('partner_alerts');
    await txn.delete('partner_links');
  }
}
