import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/backup_service.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/notifications/notification_constants.dart';
import 'package:jal_aushadhi/data/services/partner/auth_token_store.dart';
import 'package:jal_aushadhi/data/services/partner/partner_api_client.dart';
import 'package:jal_aushadhi/data/services/partner/partner_http_transport.dart';
import 'package:jal_aushadhi/data/services/partner/sync_engine.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_alert.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_link.dart';
import 'package:jal_aushadhi/domain/models/partner/sync_state.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';

typedef _Handler = Future<PartnerHttpResponse> Function(
  String method,
  Uri uri,
  Map<String, String> headers,
  String? body,
);

class _FakeTransport implements PartnerHttpTransport {
  _FakeTransport(this.handler);
  final _Handler handler;

  @override
  Future<PartnerHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 15),
  }) =>
      handler(method, uri, headers, body);
}

class _InvalidatedTokenStore implements AuthTokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<AuthTokens?> read() async => throw const KeystoreInvalidatedException();

  @override
  Future<void> write(AuthTokens tokens) async {}
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('NotificationConstants reserves disjoint 800M..899M range for partner alerts', () {
    for (var i = 0; i < 50; i++) {
      final alertId = NotificationConstants.partnerAlertId('alert-uuid-$i');
      expect(alertId, inInclusiveRange(800000000, 899999999));
      final lowStockId = NotificationConstants.medicineLowStockId('med-$i');
      final snoozeId = NotificationConstants.medicineSnoozeId('med-$i');
      final remId = NotificationConstants.medicineReminderId('med-$i');
      expect(alertId, isNot(equals(lowStockId)));
      expect(alertId, isNot(equals(snoozeId)));
      expect(alertId, isNot(equals(remId)));
    }
  });

  test('SQLite migrates v3 database cleanly to v4 preserving rows and creating partner tables', () async {
    final tempDir = await Directory.systemTemp.createTemp('jal_v3_mig_');
    final dbPath = p.join(tempDir.path, 'legacy_v3.db');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final legacy = await openDatabase(
      dbPath,
      version: 3,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE medicines (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, dosage TEXT NOT NULL, unit TEXT NOT NULL,
            format TEXT NOT NULL, scheduledTime TEXT NOT NULL, foodTiming TEXT NOT NULL,
            frequency TEXT NOT NULL, currentStock INTEGER NOT NULL, refillThreshold INTEGER NOT NULL,
            totalQuantity INTEGER NOT NULL, isActive INTEGER NOT NULL, isCritical INTEGER NOT NULL DEFAULT 0,
            instructions TEXT DEFAULT '', createdAt TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE dose_logs (
            id TEXT PRIMARY KEY, medicineId TEXT NOT NULL, medicineName TEXT NOT NULL, dosage TEXT NOT NULL,
            unit TEXT NOT NULL, action TEXT NOT NULL, timestamp TEXT NOT NULL,
            timestampMs INTEGER NOT NULL DEFAULT 0, notes TEXT,
            FOREIGN KEY (medicineId) REFERENCES medicines(id) ON DELETE CASCADE
          )
        ''');
        await db.execute('''
          CREATE TABLE water_logs (
            id TEXT PRIMARY KEY, amountMl INTEGER NOT NULL, timestamp TEXT NOT NULL,
            timestampMs INTEGER NOT NULL DEFAULT 0, mealContext TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE user_settings (
            id INTEGER PRIMARY KEY DEFAULT 1, bodyWeightKg REAL NOT NULL, calorieTarget INTEGER NOT NULL,
            activityLevel TEXT NOT NULL, wakeTime TEXT NOT NULL, sleepTime TEXT NOT NULL,
            breakfastTime TEXT NOT NULL, lunchTime TEXT NOT NULL, dinnerTime TEXT NOT NULL,
            pauseBeforeMealMinutes INTEGER DEFAULT 30, pauseAfterMealMinutes INTEGER NOT NULL,
            customTargetWaterMl INTEGER, soundEnabled INTEGER NOT NULL, hapticsEnabled INTEGER NOT NULL,
            themeMode TEXT DEFAULT 'dark', biometricLockEnabled INTEGER DEFAULT 0,
            autoRescheduleOnBoot INTEGER DEFAULT 1, hasCompletedOnboarding INTEGER DEFAULT 0
          )
        ''');
        await db.insert('medicines', {
          'id': 'legacy-med-1',
          'name': 'aspirin',
          'dosage': '75',
          'unit': 'mg',
          'format': 'pill',
          'scheduledTime': '08:00',
          'foodTiming': 'after food',
          'frequency': 'daily',
          'currentStock': 20,
          'refillThreshold': 5,
          'totalQuantity': 30,
          'isActive': 1,
          'isCritical': 1,
          'instructions': '',
          'createdAt': '2026-01-01T00:00:00Z',
        });
        await db.insert('user_settings', {
          'id': 1,
          'bodyWeightKg': 70.0,
          'calorieTarget': 2000,
          'activityLevel': 'moderate',
          'wakeTime': '07:00',
          'sleepTime': '23:00',
          'breakfastTime': '08:00',
          'lunchTime': '13:00',
          'dinnerTime': '20:00',
          'pauseBeforeMealMinutes': 30,
          'pauseAfterMealMinutes': 45,
          'soundEnabled': 1,
          'hapticsEnabled': 1,
        });
      },
    );
    await legacy.close();

    final upgraded = LocalDbService(dbPathOverride: dbPath);
    final meds = await upgraded.getMedicines();
    expect(meds.map((m) => m.id), ['legacy-med-1']);
    final state = await upgraded.syncDao.getSyncState();
    expect(state.mode, 'offline');
    expect(await upgraded.partnerDao.getLinks(), isEmpty);
    await upgraded.closeDatabase();
  });

  test('Q4/Q17 opt-in handles demo skip, custom prompt, and full vault upload without local prefs', () async {
    final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
    final tokenStore = InMemoryAuthTokenStore();
    final api = PartnerApiClient(
      baseUrl: 'https://api.test',
      tokenStore: tokenStore,
      transport: _FakeTransport((_, _, _, _) async => const PartnerHttpResponse(statusCode: 200, body: '{}')),
    );
    final engine = SyncEngine(dbService: db, apiClient: api, tokenStore: tokenStore);
    addTearDown(() => db.closeDatabase());

    // Untouched seeded demo vault
    expect(await db.syncDao.hasOnlySeedDemoData(), isTrue);
    expect(await db.syncDao.hasCustomLocalData(), isFalse);

    final resDemo = await engine.completeSignIn(
      verifyResponse: {
        'deviceId': 'dev-1',
        'isNewUser': false,
        'user': {'id': 'u-existing', 'email': 'u@example.com', 'displayName': 'Mom'},
      },
      timezoneId: 'Asia/Kolkata',
    );
    expect(resDemo, OptInResolution.ready);
    expect(await db.getMedicines(), isEmpty);

    // Custom medicine triggers Q17 prompt on existing account
    await db.insertMedicine(
      Medicine(
        id: 'custom-1',
        name: 'custom med',
        dosage: '10',
        scheduledTime: '09:00',
        createdAt: DateTime.utc(2026, 1, 1),
      ),
    );
    final promptRes = await engine.completeSignIn(
      verifyResponse: {
        'deviceId': 'dev-1',
        'isNewUser': false,
        'user': {'id': 'u-existing', 'email': 'u@example.com', 'displayName': 'Mom'},
      },
      timezoneId: 'Asia/Kolkata',
    );
    expect(promptRes, OptInResolution.promptMergeOrCloudOnly);

    // First-time new user uploads meds + water logs + hydration profile (never local UI flags)
    await db.insertWaterLog(
      WaterLog(id: 'wl-1', amountMl: 300, timestamp: DateTime.utc(2026, 1, 1, 9)),
    );
    await engine.completeSignIn(
      verifyResponse: {
        'deviceId': 'dev-1',
        'isNewUser': true,
        'user': {'id': 'u-new', 'email': 'n@example.com', 'displayName': 'New'},
      },
      timezoneId: 'Asia/Kolkata',
      uploadExistingLocalData: true,
    );
    final outbox = await db.syncDao.getDueOutboxItems(DateTime.now().millisecondsSinceEpoch + 10000);
    expect(outbox.map((e) => e.entityType), containsAll(['medicine', 'water_log', 'hydration_profile']));
    final hydrationItem = outbox.firstWhere((e) => e.entityType == 'hydration_profile');
    expect(hydrationItem.payloadJson, isNot(contains('soundEnabled')));
    expect(hydrationItem.payloadJson, isNot(contains('biometricLockEnabled')));
  });

  test('PartnerApiClient deduplicates concurrent 401 token refreshes and redacts diagnostic UUIDs', () async {
    final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
    final tokenStore = InMemoryAuthTokenStore();
    await tokenStore.write(
      const AuthTokens(
        accessToken: 'expired-access',
        refreshToken: 'refresh-1',
        expiresAtMs: 0,
        deviceId: 'dev-1',
      ),
    );
    var refreshCalls = 0;
    final api = PartnerApiClient(
      baseUrl: 'https://api.test',
      tokenStore: tokenStore,
      transport: _FakeTransport((method, uri, headers, body) async {
        if (uri.path == '/v1/auth/refresh') {
          refreshCalls += 1;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return const PartnerHttpResponse(
            statusCode: 200,
            body: '{"accessToken":"fresh-access","refreshToken":"refresh-2","expiresInSeconds":900}',
          );
        }
        return const PartnerHttpResponse(statusCode: 200, body: '{"links":[]}');
      }),
      onDiagnostic: (cat, code, summary) =>
          db.syncDao.appendDiagnostic(category: cat, statusCode: code, summary: summary),
    );
    addTearDown(() => db.closeDatabase());

    await Future.wait([
      api.pullOwnerSync(ownerUserId: '11111111-2222-3333-4444-555555555555', sinceRev: 0),
      api.pullOwnerSync(ownerUserId: '11111111-2222-3333-4444-555555555555', sinceRev: 0),
    ]);
    expect(refreshCalls, 1);

    final diags = await db.syncDao.getDiagnostics();
    expect(diags.first.summary, isNot(contains('11111111-2222-3333-4444-555555555555')));
    expect(diags.first.summary, contains(':id'));
  });

  test('SyncEngine handles 409 conflicts, 410 revocation cascade, Keystore invalidation, and leaveOnlineMode', () async {
    final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
    final tokenStore = InMemoryAuthTokenStore();
    await tokenStore.write(
      AuthTokens(
        accessToken: 'ok',
        refreshToken: 'ref',
        expiresAtMs: DateTime.now().millisecondsSinceEpoch + 600000,
        deviceId: 'dev-1',
      ),
    );
    var deletedCloud = false;
    var alarmReconciled = false;
    final api = PartnerApiClient(
      baseUrl: 'https://api.test',
      tokenStore: tokenStore,
      transport: _FakeTransport((method, uri, headers, body) async {
        if (method == 'PATCH' && uri.path.contains('med-conflict')) {
          return const PartnerHttpResponse(
            statusCode: 409,
            body: '{"error":{"code":"conflict","message":"stale","currentRev":9,"currentSnapshot":{"dosage":"1000"}}}',
          );
        }
        if (method == 'POST' && uri.path.contains('owner-revoked')) {
          return const PartnerHttpResponse(
            statusCode: 410,
            body: '{"error":{"code":"pair_revoked","message":"revoked"}}',
          );
        }
        if (method == 'GET' && uri.path == '/v1/owners/owner-me/sync') {
          return const PartnerHttpResponse(
            statusCode: 200,
            body: '{"ownerUserId":"owner-me","nextRev":5,"hasMore":false,"medicines":[{"id":"m-sync-1","name":"losartan","dosage":"50","unit":"mg","format":"pill","scheduled_time":"07:00","food_timing":"before food","frequency":"daily","current_stock":30,"refill_threshold":7,"total_quantity":30,"is_active":1,"is_critical":1,"instructions":"","created_at_ms":1700000000000,"updated_at_ms":1700000000000,"deleted_at_ms":null,"server_rev":5,"last_modified_by_user_id":"owner-me"}],"doseLogs":[],"waterLogs":[],"hydrationProfile":null,"proposals":[]}',
          );
        }
        if (method == 'GET' && uri.path == '/v1/links') {
          return const PartnerHttpResponse(statusCode: 200, body: '{"links":[]}');
        }
        if (method == 'GET' && uri.path == '/v1/alerts') {
          return const PartnerHttpResponse(statusCode: 200, body: '{"alerts":[]}');
        }
        if (method == 'DELETE' && uri.path == '/v1/me') {
          deletedCloud = true;
          return const PartnerHttpResponse(statusCode: 200, body: '{"ok":true}');
        }
        return const PartnerHttpResponse(statusCode: 503, body: '{"error":{"code":"down","message":"retry"}}');
      }),
    );
    final engine = SyncEngine(
      dbService: db,
      apiClient: api,
      tokenStore: tokenStore,
      onOwnerAlarmsChanged: () => alarmReconciled = true,
    );
    addTearDown(() => db.closeDatabase());

    final now = DateTime.now().millisecondsSinceEpoch;
    await db.syncDao.saveSyncState(
      const SyncState(mode: 'online', userId: 'owner-me', email: 'me@example.com', deviceId: 'dev-1'),
    );
    await db.partnerDao.upsertLinks([
      PartnerLink(
        id: 'link-rev',
        ownerUserId: 'owner-revoked',
        partnerUserId: 'owner-me',
        direction: 'incoming_partner',
        peerDisplayName: 'Ex Partner',
        peerTimezoneId: 'UTC',
        status: 'active',
        updatedAtMs: now,
      ),
    ]);
    await db.syncDao.enqueueOutbox(
      SyncOutboxItem(
        id: 'o-1',
        idempotencyKey: 'idem-conflict',
        ownerUserId: 'owner-me',
        entityType: 'medicine',
        entityId: 'med-conflict',
        httpMethod: 'PATCH',
        endpointPath: '/v1/owners/owner-me/medicines/med-conflict',
        payloadJson: '{"dosage":"750"}',
        nextRetryMs: now - 10,
        createdAtMs: now - 10,
      ),
    );
    await db.syncDao.enqueueOutbox(
      SyncOutboxItem(
        id: 'o-2',
        idempotencyKey: 'idem-revoked',
        ownerUserId: 'owner-revoked',
        entityType: 'water_log',
        httpMethod: 'POST',
        endpointPath: '/v1/owners/owner-revoked/water-logs',
        payloadJson: '{"amountMl":250}',
        nextRetryMs: now - 5,
        createdAtMs: now - 5,
      ),
    );
    await db.syncDao.enqueueOutbox(
      SyncOutboxItem(
        id: 'o-3',
        idempotencyKey: 'idem-503',
        ownerUserId: 'owner-me',
        entityType: 'water_log',
        httpMethod: 'POST',
        endpointPath: '/v1/owners/owner-me/water-logs',
        payloadJson: '{"amountMl":250}',
        nextRetryMs: now - 1,
        createdAtMs: now - 1,
      ),
    );

    final drain = await engine.drainOutbox();
    expect(drain.conflicts, 1);
    expect(drain.revoked, 1);
    expect(drain.failedTransient, 1);
    expect(await db.syncDao.getOpenConflicts(), hasLength(1));
    expect(await db.partnerDao.getLinks(), isEmpty);

    await engine.syncAll();
    expect(alarmReconciled, isTrue);
    expect((await db.getMedicines()).any((m) => m.id == 'm-sync-1'), isTrue);

    // Pause mode keeps account metadata
    await engine.leaveOnlineMode(deleteCloudData: false);
    final paused = await db.syncDao.getSyncState();
    expect(paused.mode, 'offline');
    expect(paused.syncPaused, isTrue);

    // Resume and delete cloud account completely
    await db.syncDao.saveSyncState(paused.copyWith(mode: 'online', syncPaused: false));
    await engine.leaveOnlineMode(deleteCloudData: true);
    expect(deletedCloud, isTrue);
    final wiped = await db.syncDao.getSyncState();
    expect(wiped.userId, isNull);
    expect(await tokenStore.read(), isNull);

    // Keystore invalidation pauses sync without throwing
    final badStore = _InvalidatedTokenStore();
    final badApi = PartnerApiClient(
      baseUrl: 'https://api.test',
      tokenStore: badStore,
      transport: _FakeTransport((_, _, _, _) async => const PartnerHttpResponse(statusCode: 200, body: '{}')),
    );
    final badEngine = SyncEngine(dbService: db, apiClient: badApi, tokenStore: badStore);
    await db.syncDao.saveSyncState(
      const SyncState(mode: 'online', userId: 'owner-me', email: 'me@example.com', deviceId: 'dev-1'),
    );
    await db.syncDao.enqueueOutbox(
      SyncOutboxItem(
        id: 'o-4',
        idempotencyKey: 'idem-bad-ks',
        ownerUserId: 'owner-me',
        entityType: 'water_log',
        httpMethod: 'POST',
        endpointPath: '/v1/owners/owner-me/water-logs',
        payloadJson: '{"amountMl":200}',
        nextRetryMs: now - 1,
        createdAtMs: now - 1,
      ),
    );
    await badEngine.drainOutbox();
    expect((await db.syncDao.getSyncState()).syncPaused, isTrue);
  });

  test('BackupService blocks replace while online, merges missing rows, and excludes partner tables', () async {
    final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
    final backup = BackupService(dbService: db);
    addTearDown(() => db.closeDatabase());

    final exported = await backup.exportVault();
    expect(exported, isNot(contains('sync_outbox')));
    expect(exported, isNot(contains('partner_cache_medicines')));

    final blocked = await backup.restoreVault(exported, isOnlineMode: true);
    expect(blocked.success, isFalse);

    // Remove one seeded med and merge backup back without losing a new med
    await db.insertMedicine(
      Medicine(
        id: 'keep-me',
        name: 'keep',
        dosage: '5',
        scheduledTime: '10:00',
        createdAt: DateTime.utc(2026, 2, 1),
      ),
    );
    final merged = await backup.mergeVault(exported);
    expect(merged.success, isTrue);
    expect((await db.getMedicines()).any((m) => m.id == 'keep-me'), isTrue);

    // Partner alerts cap at 300 rows and clearAllData wipes sync + partner tables
    final alerts = List.generate(
      320,
      (i) => PartnerAlert(
        id: 'pa-$i',
        ownerUserId: 'o1',
        alertType: 'manual_nudge',
        title: 't',
        body: 'b',
        redactedBody: 'r',
        createdAtMs: i,
      ),
    );
    await db.partnerDao.upsertAlerts(alerts);
    expect((await db.partnerDao.getAlerts(limit: 400)).length, 300);

    await db.clearAllData();
    expect(await db.partnerDao.getAlerts(limit: 400), isEmpty);
    expect((await db.syncDao.getSyncState()).mode, 'offline');
  });
}
