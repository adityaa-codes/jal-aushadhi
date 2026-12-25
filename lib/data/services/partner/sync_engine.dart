import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/models/partner/hydration_profile.dart';
import '../../../domain/models/partner/partner_alert.dart';
import '../../../domain/models/partner/partner_link.dart';
import '../../../domain/models/partner/sync_conflict.dart';
import '../../../domain/models/partner/sync_state.dart';
import '../local_db_service.dart';
import 'auth_token_store.dart';
import 'partner_api_client.dart';

/// User choice required when signing into an existing cloud account with local data (Q17).
enum OptInResolution {
  ready,
  promptMergeOrCloudOnly,
}

/// Summary returned after draining queued outbound mutations.
class OutboxDrainResult {
  final int succeeded;
  final int conflicts;
  final int revoked;
  final int failedTransient;

  const OutboxDrainResult({
    this.succeeded = 0,
    this.conflicts = 0,
    this.revoked = 0,
    this.failedTransient = 0,
  });
}

/// Coordinates outbox flushing, delta pulls, conflict capture, and online/offline transitions.
class SyncEngine {
  SyncEngine({
    required LocalDbService dbService,
    required PartnerApiClient apiClient,
    required AuthTokenStore tokenStore,
    void Function()? onOwnerAlarmsChanged,
    int Function()? clockMs,
    Uuid uuid = const Uuid(),
  })  : _db = dbService,
        _api = apiClient,
        _tokenStore = tokenStore,
        _onOwnerAlarmsChanged = onOwnerAlarmsChanged,
        _clockMs = clockMs ?? _defaultClockMs,
        _uuid = uuid;

  final LocalDbService _db;
  final PartnerApiClient _api;
  final AuthTokenStore _tokenStore;
  final void Function()? _onOwnerAlarmsChanged;
  final int Function() _clockMs;
  final Uuid _uuid;

  static int _defaultClockMs() => DateTime.now().millisecondsSinceEpoch;

  /// Evaluates Q4 / Q17 local vault state after email and password sign-in and transitions into Online Mode.
  Future<OptInResolution> completeSignIn({
    required Map<String, dynamic> verifyResponse,
    required String timezoneId,
    bool? uploadExistingLocalData,
    bool? mergeCustomLocalIntoCloud,
  }) async {
    final user = verifyResponse['user'] as Map<String, dynamic>;
    final userId = user['id'] as String;
    final email = user['email'] as String;
    final displayName = (user['displayName'] as String?) ?? 'User';
    final deviceId = verifyResponse['deviceId'] as String;
    final isNewUser = (verifyResponse['isNewUser'] as bool?) ?? false;

    final onlyDemo = await _db.syncDao.hasOnlySeedDemoData();
    final hasCustom = await _db.syncDao.hasCustomLocalData();

    if (!isNewUser && hasCustom && mergeCustomLocalIntoCloud == null) {
      return OptInResolution.promptMergeOrCloudOnly;
    }

    if (!isNewUser && onlyDemo) {
      await _db.syncDao.clearSeedDemoData();
    } else if (!isNewUser && mergeCustomLocalIntoCloud == false) {
      await _clearOwnerLocalTables();
    } else if (isNewUser && uploadExistingLocalData == false) {
      await _clearOwnerLocalTables();
    }

    final state = SyncState(
      mode: 'online',
      userId: userId,
      email: email,
      displayName: displayName,
      deviceId: deviceId,
      timezoneId: timezoneId,
      lastCursorRev: 0,
      lastSyncedAtMs: _clockMs(),
      syncPaused: false,
    );
    await _db.syncDao.saveSyncState(state);

    final shouldUploadLocal = (isNewUser && (uploadExistingLocalData ?? true)) ||
        (!isNewUser && mergeCustomLocalIntoCloud == true);
    if (shouldUploadLocal) {
      await _enqueueLocalVaultForUpload(userId, timezoneId);
    }

    await _db.syncDao.appendDiagnostic(
      category: 'auth',
      statusCode: 200,
      summary: 'signed in (newUser=$isNewUser)',
      tsMs: _clockMs(),
    );
    return OptInResolution.ready;
  }

  /// Drains due outbox mutations, preserving 409 drafts in `sync_conflicts` (Q20)
  /// and tearing down revoked links on `410 pair_revoked`.
  Future<OutboxDrainResult> drainOutbox() async {
    final state = await _db.syncDao.getSyncState();
    if (!state.isOnlineMode) {
      return const OutboxDrainResult();
    }
    final now = _clockMs();
    final items = await _db.syncDao.getDueOutboxItems(now);
    var succeeded = 0;
    var conflicts = 0;
    var revoked = 0;
    var failedTransient = 0;

    for (final item in items) {
      try {
        await _api.sendRawMutation(
          method: item.httpMethod,
          path: item.endpointPath,
          rawJsonBody: item.payloadJson,
          idempotencyKey: item.idempotencyKey,
        );
        await _db.syncDao.deleteOutboxItem(item.id);
        succeeded += 1;
      } on KeystoreInvalidatedException {
        await _handleKeystoreInvalidated();
        break;
      } on PartnerApiException catch (e) {
        if (e.isConflict) {
          await _db.syncDao.insertConflict(
            SyncConflict(
              id: _uuid.v4(),
              ownerUserId: item.ownerUserId,
              entityType: item.entityType,
              entityId: item.entityId ?? '',
              localDraftJson: item.payloadJson,
              serverSnapshotJson: json.encode(e.currentSnapshot ?? const {}),
              serverRev: e.currentRev ?? 0,
              createdAtMs: now,
            ),
          );
          await _db.syncDao.deleteOutboxItem(item.id);
          await _db.syncDao.appendDiagnostic(
            category: 'conflict',
            statusCode: 409,
            summary: 'saved conflict draft for ${item.entityType}',
            tsMs: now,
          );
          conflicts += 1;
        } else if (e.isPairRevoked) {
          await _db.partnerDao.revokeLinksForOwner(item.ownerUserId);
          await _db.syncDao.deleteOutboxForOwner(item.ownerUserId);
          await _db.syncDao.appendDiagnostic(
            category: 'link',
            statusCode: 410,
            summary: 'pair revoked; purged queued writes',
            tsMs: now,
          );
          revoked += 1;
        } else if (e.isTransient) {
          final nextAttempts = item.attempts + 1;
          final backoffSeconds = min(3600, 15 * (1 << min(nextAttempts, 8)));
          await _db.syncDao.markOutboxFailed(
            id: item.id,
            attempts: nextAttempts,
            nextRetryMs: now + (e.retryAfterSeconds ?? backoffSeconds) * 1000,
            error: e.code,
          );
          failedTransient += 1;
        } else {
          await _db.syncDao.deleteOutboxItem(item.id);
          await _db.syncDao.appendDiagnostic(
            category: 'outbox',
            statusCode: e.statusCode,
            summary: 'dropped non-retryable ${e.code}',
            tsMs: now,
          );
        }
      } catch (e) {
        final nextAttempts = item.attempts + 1;
        final backoffSeconds = min(3600, 15 * (1 << min(nextAttempts, 8)));
        await _db.syncDao.markOutboxFailed(
          id: item.id,
          attempts: nextAttempts,
          nextRetryMs: now + backoffSeconds * 1000,
          error: 'network_error:${e.runtimeType}',
        );
        failedTransient += 1;
      }
    }

    return OutboxDrainResult(
      succeeded: succeeded,
      conflicts: conflicts,
      revoked: revoked,
      failedTransient: failedTransient,
    );
  }

  /// Refreshes partner links and pulls delta revisions for the owner and all active linked owners.
  Future<void> syncAll() async {
    final state = await _db.syncDao.getSyncState();
    if (!state.isOnlineMode || state.userId == null) return;

    await drainOutbox();
    await _refreshLinks();
    await pullOwnerDelta(state.userId!, isSelf: true);

    final incoming = await _db.partnerDao.getActiveIncomingLinks();
    for (final link in incoming) {
      await pullOwnerDelta(link.ownerUserId, isSelf: false, link: link);
    }

    final alertsJson = await _api.listAlerts();
    final alertList = ((alertsJson['alerts'] as List?) ?? const [])
        .map((e) => PartnerAlert.fromDbOrApiMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (alertList.isNotEmpty) {
      await _db.partnerDao.upsertAlerts(alertList);
    }
  }

  Future<void> _refreshLinks() async {
    final existing = await _db.partnerDao.getLinks();
    final existingCursors = {for (final l in existing) l.id: l.lastCursorRev};
    final res = await _api.listLinks();
    final rawLinks = (res['links'] as List?) ?? const [];
    final links = rawLinks.map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      final id = map['id'] as String;
      return PartnerLink.fromApiJson(map, lastCursorRev: existingCursors[id] ?? 0);
    }).toList();
    await _db.partnerDao.upsertLinks(links);
  }

  /// Pulls paged `serverRev` deltas for either the signed-in owner or a linked partner.
  Future<void> pullOwnerDelta(
    String ownerUserId, {
    required bool isSelf,
    PartnerLink? link,
  }) async {
    final state = await _db.syncDao.getSyncState();
    var cursor = isSelf ? state.lastCursorRev : (link?.lastCursorRev ?? 0);
    var ownerMedsChanged = false;

    while (true) {
      final Map<String, dynamic> page;
      try {
        page = await _api.pullOwnerSync(ownerUserId: ownerUserId, sinceRev: cursor);
      } on PartnerApiException catch (e) {
        if (!isSelf && e.isPairRevoked) {
          await _db.partnerDao.revokeLinksForOwner(ownerUserId);
          await _db.syncDao.deleteOutboxForOwner(ownerUserId);
          return;
        }
        rethrow;
      }

      final nextRev = (page['nextRev'] as num?)?.toInt() ?? cursor;
      final hasMore = (page['hasMore'] as bool?) ?? false;
      final meds = _mapList(page['medicines']);
      final doseLogs = _mapList(page['doseLogs']);
      final waterLogs = _mapList(page['waterLogs']);
      final hydration = page['hydrationProfile'] is Map<String, dynamic>
          ? page['hydrationProfile'] as Map<String, dynamic>
          : null;
      final proposals = _mapList(page['proposals']);

      if (isSelf) {
        if (meds.isNotEmpty) ownerMedsChanged = true;
        await _applySelfDeltaBatch(
          nextRev: nextRev,
          medicines: meds,
          doseLogs: doseLogs,
          waterLogs: waterLogs,
        );
      } else if (link != null) {
        await _db.partnerDao.applyPartnerSyncBatch(
          linkId: link.id,
          ownerUserId: ownerUserId,
          nextRev: nextRev,
          medicines: meds,
          doseLogs: doseLogs,
          waterLogs: waterLogs,
          hydrationProfile: hydration,
          proposals: proposals,
          nowMs: _clockMs(),
        );
      }

      cursor = nextRev;
      if (!hasMore) break;
    }

    if (isSelf && ownerMedsChanged) {
      _onOwnerAlarmsChanged?.call();
    }
  }

  Future<void> _applySelfDeltaBatch({
    required int nextRev,
    required List<Map<String, dynamic>> medicines,
    required List<Map<String, dynamic>> doseLogs,
    required List<Map<String, dynamic>> waterLogs,
  }) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      for (final m in medicines) {
        final deletedAt = m['deleted_at_ms'];
        if (deletedAt != null) {
          await txn.delete('medicines', where: 'id = ?', whereArgs: [m['id']]);
          continue;
        }
        final createdAtMs = (m['created_at_ms'] as num?)?.toInt() ?? _clockMs();
        await txn.insert(
          'medicines',
          {
            'id': m['id'],
            'name': m['name'],
            'dosage': m['dosage'],
            'unit': m['unit'],
            'format': m['format'],
            'scheduledTime': m['scheduled_time'],
            'foodTiming': m['food_timing'],
            'frequency': m['frequency'],
            'currentStock': m['current_stock'],
            'refillThreshold': m['refill_threshold'],
            'totalQuantity': m['total_quantity'],
            'isActive': m['is_active'],
            'isCritical': m['is_critical'] ?? 0,
            'instructions': m['instructions'] ?? '',
            'createdAt': DateTime.fromMillisecondsSinceEpoch(createdAtMs, isUtc: true)
                .toIso8601String(),
            'updatedAtMs': m['updated_at_ms'] ?? 0,
            'deletedAtMs': null,
            'serverRev': m['server_rev'] ?? 0,
            'lastModifiedByUserId': m['last_modified_by_user_id'],
            'isSeedDemo': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final dl in doseLogs) {
        if (dl['deleted_at_ms'] != null) {
          await txn.delete('dose_logs', where: 'id = ?', whereArgs: [dl['id']]);
          continue;
        }
        final tsMs = (dl['timestamp_ms'] as num?)?.toInt() ?? _clockMs();
        await txn.insert(
          'dose_logs',
          {
            'id': dl['id'],
            'medicineId': dl['medicine_id'],
            'medicineName': dl['medicine_name'],
            'dosage': dl['dosage'],
            'unit': dl['unit'],
            'action': dl['action'],
            'timestamp':
                DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toIso8601String(),
            'timestampMs': tsMs,
            'notes': dl['notes'],
            'scheduledSlotMs': dl['scheduled_slot_ms'],
            'updatedAtMs': dl['created_at_ms'] ?? tsMs,
            'deletedAtMs': null,
            'serverRev': dl['server_rev'] ?? 0,
            'loggedByUserId': dl['logged_by_user_id'],
            'stockDelta': dl['stock_delta'] ?? 0,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      for (final wl in waterLogs) {
        if (wl['deleted_at_ms'] != null) {
          await txn.delete('water_logs', where: 'id = ?', whereArgs: [wl['id']]);
          continue;
        }
        final tsMs = (wl['timestamp_ms'] as num?)?.toInt() ?? _clockMs();
        await txn.insert(
          'water_logs',
          {
            'id': wl['id'],
            'amountMl': wl['amount_ml'],
            'timestamp':
                DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toIso8601String(),
            'timestampMs': tsMs,
            'mealContext': wl['meal_context'],
            'updatedAtMs': wl['created_at_ms'] ?? tsMs,
            'deletedAtMs': null,
            'serverRev': wl['server_rev'] ?? 0,
            'loggedByUserId': wl['logged_by_user_id'],
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.update(
        'sync_state',
        {'lastCursorRev': nextRev, 'lastSyncedAtMs': _clockMs()},
        where: 'id = 1',
      );
    });
  }

  /// Leaves Online Mode cleanly (Q6): either pauses sync keeping cloud copy,
  /// or deletes the cloud account and wipes partner caches while keeping local owner data.
  Future<void> leaveOnlineMode({required bool deleteCloudData}) async {
    if (deleteCloudData) {
      await _api.deleteAccount();
      final db = await _db.database;
      await db.transaction((txn) async {
        await _db.partnerDao.clearAllInTransaction(txn);
        await _db.syncDao.clearAllInTransaction(txn);
      });
      return;
    }

    final current = await _db.syncDao.getSyncState();
    await _db.syncDao.saveSyncState(
      current.copyWith(mode: 'offline', syncPaused: true),
    );
  }

  Future<void> _handleKeystoreInvalidated() async {
    await _tokenStore.clear();
    final current = await _db.syncDao.getSyncState();
    await _db.syncDao.saveSyncState(
      current.copyWith(mode: 'offline', syncPaused: true),
    );
    await _db.syncDao.appendDiagnostic(
      category: 'auth',
      summary: 'secure storage key invalidated; sign in again',
      tsMs: _clockMs(),
    );
  }

  Future<void> _enqueueLocalVaultForUpload(String userId, String timezoneId) async {
    final now = _clockMs();
    final meds = await _db.getMedicines();
    for (final med in meds) {
      await _db.syncDao.enqueueOutbox(
        SyncOutboxItem(
          id: _uuid.v4(),
          idempotencyKey: 'upload-med-${med.id}',
          ownerUserId: userId,
          entityType: 'medicine',
          entityId: med.id,
          httpMethod: 'POST',
          endpointPath: '/v1/owners/$userId/medicines',
          payloadJson: json.encode({
            'id': med.id,
            'name': med.name,
            'dosage': med.dosage,
            'unit': med.unit,
            'format': med.format,
            'scheduledTime': med.scheduledTime,
            'foodTiming': med.foodTiming,
            'frequency': med.frequency,
            'currentStock': med.currentStock,
            'refillThreshold': med.refillThreshold,
            'totalQuantity': med.totalQuantity,
            'isActive': med.isActive,
            'isCritical': med.isCritical,
            'instructions': med.instructions,
          }),
          nextRetryMs: now,
          createdAtMs: now,
        ),
      );
    }

    final doseLogs = await _db.getDoseLogs();
    for (final dl in doseLogs) {
      await _db.syncDao.enqueueOutbox(
        SyncOutboxItem(
          id: _uuid.v4(),
          idempotencyKey: 'upload-dose-${dl.id}',
          ownerUserId: userId,
          entityType: 'dose_log',
          entityId: dl.id,
          httpMethod: 'POST',
          endpointPath: '/v1/owners/$userId/dose-logs',
          payloadJson: json.encode({
            'id': dl.id,
            'medicineId': dl.medicineId,
            'action': dl.action,
            'timestampMs': dl.timestamp.millisecondsSinceEpoch,
            'notes': dl.notes,
            'stockDelta': 0,
          }),
          nextRetryMs: now,
          createdAtMs: now,
        ),
      );
    }

    final waterLogs = await _db.getAllWaterLogs();
    for (final wl in waterLogs) {
      await _db.syncDao.enqueueOutbox(
        SyncOutboxItem(
          id: _uuid.v4(),
          idempotencyKey: 'upload-water-${wl.id}',
          ownerUserId: userId,
          entityType: 'water_log',
          entityId: wl.id,
          httpMethod: 'POST',
          endpointPath: '/v1/owners/$userId/water-logs',
          payloadJson: json.encode({
            'id': wl.id,
            'amountMl': wl.amountMl,
            'timestampMs': wl.timestamp.millisecondsSinceEpoch,
            'mealContext': wl.mealContext,
          }),
          nextRetryMs: now,
          createdAtMs: now,
        ),
      );
    }

    final settings = await _db.getUserSettings();
    final profile = HydrationProfile.fromUserSettings(
      settings,
      ownerUserId: userId,
      timezoneId: timezoneId,
    );
    await _db.syncDao.enqueueOutbox(
      SyncOutboxItem(
        id: _uuid.v4(),
        idempotencyKey: 'upload-hydration-$userId',
        ownerUserId: userId,
        entityType: 'hydration_profile',
        entityId: userId,
        httpMethod: 'PUT',
        endpointPath: '/v1/owners/$userId/hydration-profile',
        payloadJson: json.encode(profile.toApiJson()),
        nextRetryMs: now,
        createdAtMs: now,
      ),
    );
  }

  Future<void> _clearOwnerLocalTables() async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.delete('dose_logs');
      await txn.delete('water_logs');
      await txn.delete('medicines');
    });
  }

  List<Map<String, dynamic>> _mapList(Object? raw) {
    if (raw is! List) return const [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
