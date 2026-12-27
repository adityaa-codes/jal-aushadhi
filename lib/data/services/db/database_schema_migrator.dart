import 'package:sqflite/sqflite.dart';
import 'demo_vault_seeder.dart';

/// Owns SQLite schema creation and transactional version migrations.
class DatabaseSchemaMigrator {
  /// Registers an optional callback invoked after initial schema creation completes.
  const DatabaseSchemaMigrator({
    required DemoVaultSeeder seeder,
    void Function()? onSchemaCreated,
  })  : _seeder = seeder,
        _onSchemaCreated = onSchemaCreated;

  final DemoVaultSeeder _seeder;
  final void Function()? _onSchemaCreated;

  /// Current SQLite schema revision (`v5` adds refill pack memory, meal anchors, personal containers, and grace window).
  static const int databaseVersion = 5;

  static final RegExp _identifierPattern = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');

  static const Map<String, Map<String, String>> _allowedMigrationColumns = {
    'user_settings': {
      'themeMode': "TEXT DEFAULT 'system'",
      'biometricLockEnabled': 'INTEGER DEFAULT 0',
      'autoRescheduleOnBoot': 'INTEGER DEFAULT 1',
      'pauseBeforeMealMinutes': 'INTEGER DEFAULT 30',
      'customTargetWaterMl': 'INTEGER',
      'hasCompletedOnboarding': 'INTEGER DEFAULT 0',
      'waterContainerSmallMl': 'INTEGER NOT NULL DEFAULT 150',
      'waterContainerMediumMl': 'INTEGER NOT NULL DEFAULT 250',
      'waterContainerLargeMl': 'INTEGER NOT NULL DEFAULT 500',
      'primaryWaterContainer': "TEXT NOT NULL DEFAULT 'medium'",
      'partnerGraceMinutes': 'INTEGER NOT NULL DEFAULT 30',
    },
    'medicines': {
      'isCritical': 'INTEGER DEFAULT 0',
      'instructions': "TEXT DEFAULT ''",
      'lastRefillSize': 'INTEGER NOT NULL DEFAULT 30',
      'mealAnchor': 'TEXT',
      'updatedAtMs': 'INTEGER NOT NULL DEFAULT 0',
      'deletedAtMs': 'INTEGER',
      'serverRev': 'INTEGER NOT NULL DEFAULT 0',
      'lastModifiedByUserId': 'TEXT',
      'isSeedDemo': 'INTEGER NOT NULL DEFAULT 0',
    },
    'dose_logs': {
      'timestampMs': 'INTEGER NOT NULL DEFAULT 0',
      'scheduledSlotMs': 'INTEGER',
      'updatedAtMs': 'INTEGER NOT NULL DEFAULT 0',
      'deletedAtMs': 'INTEGER',
      'serverRev': 'INTEGER NOT NULL DEFAULT 0',
      'loggedByUserId': 'TEXT',
      'stockDelta': 'INTEGER NOT NULL DEFAULT 0',
    },
    'water_logs': {
      'timestampMs': 'INTEGER NOT NULL DEFAULT 0',
      'updatedAtMs': 'INTEGER NOT NULL DEFAULT 0',
      'deletedAtMs': 'INTEGER',
      'serverRev': 'INTEGER NOT NULL DEFAULT 0',
      'loggedByUserId': 'TEXT',
    },
  };

  /// Enables SQLite foreign key enforcement for the connection.
  Future<void> configure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// Creates the initial v4 schema and seeds starter vault rows.
  Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE medicines (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        format TEXT NOT NULL,
        scheduledTime TEXT NOT NULL,
        foodTiming TEXT NOT NULL,
        frequency TEXT NOT NULL,
        currentStock INTEGER NOT NULL,
        refillThreshold INTEGER NOT NULL,
        totalQuantity INTEGER NOT NULL,
        isActive INTEGER NOT NULL,
        isCritical INTEGER NOT NULL DEFAULT 0,
        instructions TEXT DEFAULT '',
        lastRefillSize INTEGER NOT NULL DEFAULT 30,
        mealAnchor TEXT,
        createdAt TEXT NOT NULL,
        updatedAtMs INTEGER NOT NULL DEFAULT 0,
        deletedAtMs INTEGER,
        serverRev INTEGER NOT NULL DEFAULT 0,
        lastModifiedByUserId TEXT,
        isSeedDemo INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE dose_logs (
        id TEXT PRIMARY KEY,
        medicineId TEXT NOT NULL,
        medicineName TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        action TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        timestampMs INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        scheduledSlotMs INTEGER,
        updatedAtMs INTEGER NOT NULL DEFAULT 0,
        deletedAtMs INTEGER,
        serverRev INTEGER NOT NULL DEFAULT 0,
        loggedByUserId TEXT,
        stockDelta INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (medicineId) REFERENCES medicines(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE water_logs (
        id TEXT PRIMARY KEY,
        amountMl INTEGER NOT NULL,
        timestamp TEXT NOT NULL,
        timestampMs INTEGER NOT NULL DEFAULT 0,
        mealContext TEXT NOT NULL,
        updatedAtMs INTEGER NOT NULL DEFAULT 0,
        deletedAtMs INTEGER,
        serverRev INTEGER NOT NULL DEFAULT 0,
        loggedByUserId TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE user_settings (
        id INTEGER PRIMARY KEY DEFAULT 1,
        bodyWeightKg REAL NOT NULL,
        calorieTarget INTEGER NOT NULL,
        activityLevel TEXT NOT NULL,
        wakeTime TEXT NOT NULL,
        sleepTime TEXT NOT NULL,
        breakfastTime TEXT NOT NULL,
        lunchTime TEXT NOT NULL,
        dinnerTime TEXT NOT NULL,
        pauseBeforeMealMinutes INTEGER DEFAULT 30,
        pauseAfterMealMinutes INTEGER NOT NULL,
        customTargetWaterMl INTEGER,
        soundEnabled INTEGER NOT NULL,
        hapticsEnabled INTEGER NOT NULL,
        themeMode TEXT DEFAULT 'system',
        biometricLockEnabled INTEGER DEFAULT 0,
        autoRescheduleOnBoot INTEGER DEFAULT 1,
        hasCompletedOnboarding INTEGER DEFAULT 0,
        waterContainerSmallMl INTEGER NOT NULL DEFAULT 150,
        waterContainerMediumMl INTEGER NOT NULL DEFAULT 250,
        waterContainerLargeMl INTEGER NOT NULL DEFAULT 500,
        primaryWaterContainer TEXT NOT NULL DEFAULT 'medium',
        partnerGraceMinutes INTEGER NOT NULL DEFAULT 30
      )
    ''');

    await db.execute('CREATE INDEX idx_dose_logs_ts ON dose_logs (timestampMs)');
    await db.execute('CREATE INDEX idx_dose_logs_med ON dose_logs (medicineId)');
    await db.execute('CREATE INDEX idx_water_logs_ts ON water_logs (timestampMs)');
    await _createV4Tables(db);

    await _seeder.seedInitialData(db);
    _onSchemaCreated?.call();
  }

  /// Runs sequential schema upgrades inside sqflite's outer upgrade transaction.
  Future<void> upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _upgradeV1ToV2(db);
    }
    if (oldVersion < 3) {
      await _upgradeV2ToV3(db);
    }
    if (oldVersion < 4) {
      await _upgradeV3ToV4(db);
    }
    if (oldVersion < 5) {
      await _upgradeV4ToV5(db);
    }
  }

  Future<void> _upgradeV4ToV5(Database db) async {
    await _addColumnIfMissing(db, 'medicines', 'lastRefillSize');
    await _addColumnIfMissing(db, 'medicines', 'mealAnchor');
    await _addColumnIfMissing(db, 'user_settings', 'waterContainerSmallMl');
    await _addColumnIfMissing(db, 'user_settings', 'waterContainerMediumMl');
    await _addColumnIfMissing(db, 'user_settings', 'waterContainerLargeMl');
    await _addColumnIfMissing(db, 'user_settings', 'primaryWaterContainer');
    await _addColumnIfMissing(db, 'user_settings', 'partnerGraceMinutes');
    await db.execute(
      'UPDATE medicines SET lastRefillSize = totalQuantity WHERE totalQuantity > 0',
    );
  }

  Future<void> _addColumnIfMissing(
    DatabaseExecutor db,
    String table,
    String column,
  ) async {
    final tableColumns = _allowedMigrationColumns[table];
    if (tableColumns == null ||
        !_identifierPattern.hasMatch(table) ||
        !_identifierPattern.hasMatch(column)) {
      throw ArgumentError('Unsupported migration target $table.$column');
    }
    final definition = tableColumns[column];
    if (definition == null) {
      throw ArgumentError('Unlisted migration column $table.$column');
    }

    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((col) => col['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _upgradeV1ToV2(Database db) async {
    await _addColumnIfMissing(db, 'user_settings', 'themeMode');
    await _addColumnIfMissing(db, 'user_settings', 'biometricLockEnabled');
    await _addColumnIfMissing(db, 'user_settings', 'autoRescheduleOnBoot');
    await _addColumnIfMissing(db, 'user_settings', 'pauseBeforeMealMinutes');
    await _addColumnIfMissing(db, 'user_settings', 'customTargetWaterMl');
    await _addColumnIfMissing(db, 'user_settings', 'hasCompletedOnboarding');
    await _addColumnIfMissing(db, 'medicines', 'isCritical');
    await _addColumnIfMissing(db, 'medicines', 'instructions');
    await _addColumnIfMissing(db, 'dose_logs', 'timestampMs');
    await _addColumnIfMissing(db, 'water_logs', 'timestampMs');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_dose_logs_ts ON dose_logs (timestampMs)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_water_logs_ts ON water_logs (timestampMs)',
    );

    // sqflite executes onUpgrade inside a transaction; do not nest db.transaction().
    await _backfillTimestampMs(db, 'dose_logs');
    await _backfillTimestampMs(db, 'water_logs');

    final medRows = await db.query('medicines', columns: ['id', 'createdAt']);
    for (final row in medRows) {
      final rawTs = row['createdAt'] as String?;
      final parsed = rawTs != null ? DateTime.tryParse(rawTs) : null;
      if (parsed != null) {
        await db.update(
          'medicines',
          {'createdAt': parsed.toUtc().toIso8601String()},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
  }

  Future<void> _backfillTimestampMs(Database db, String table) async {
    final rows = await db.query(table, columns: ['id', 'timestamp', 'timestampMs']);
    for (final row in rows) {
      final rawTs = row['timestamp'] as String?;
      final parsed = rawTs != null ? DateTime.tryParse(rawTs) : null;
      if (parsed != null) {
        await db.update(
          table,
          {
            'timestamp': parsed.toUtc().toIso8601String(),
            'timestampMs': parsed.millisecondsSinceEpoch,
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
    }
  }

  Future<void> _upgradeV2ToV3(Database db) async {
    // Purge orphaned dose logs referencing deleted medicines before adding FK constraint.
    await db.execute(
      'DELETE FROM dose_logs WHERE medicineId NOT IN (SELECT id FROM medicines)',
    );

    await db.execute('''
      CREATE TABLE dose_logs_v3 (
        id TEXT PRIMARY KEY,
        medicineId TEXT NOT NULL,
        medicineName TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        action TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        timestampMs INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        FOREIGN KEY (medicineId) REFERENCES medicines(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      INSERT INTO dose_logs_v3 (
        id, medicineId, medicineName, dosage, unit, action, timestamp, timestampMs, notes
      )
      SELECT
        id, medicineId, medicineName, dosage, unit, action, timestamp, timestampMs, notes
      FROM dose_logs
    ''');

    await db.execute('DROP TABLE dose_logs');
    await db.execute('ALTER TABLE dose_logs_v3 RENAME TO dose_logs');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_dose_logs_ts ON dose_logs (timestampMs)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_dose_logs_med ON dose_logs (medicineId)',
    );
  }

  Future<void> _upgradeV3ToV4(Database db) async {
    await _addColumnIfMissing(db, 'medicines', 'updatedAtMs');
    await _addColumnIfMissing(db, 'medicines', 'deletedAtMs');
    await _addColumnIfMissing(db, 'medicines', 'serverRev');
    await _addColumnIfMissing(db, 'medicines', 'lastModifiedByUserId');
    await _addColumnIfMissing(db, 'medicines', 'isSeedDemo');

    await _addColumnIfMissing(db, 'dose_logs', 'scheduledSlotMs');
    await _addColumnIfMissing(db, 'dose_logs', 'updatedAtMs');
    await _addColumnIfMissing(db, 'dose_logs', 'deletedAtMs');
    await _addColumnIfMissing(db, 'dose_logs', 'serverRev');
    await _addColumnIfMissing(db, 'dose_logs', 'loggedByUserId');
    await _addColumnIfMissing(db, 'dose_logs', 'stockDelta');

    await _addColumnIfMissing(db, 'water_logs', 'updatedAtMs');
    await _addColumnIfMissing(db, 'water_logs', 'deletedAtMs');
    await _addColumnIfMissing(db, 'water_logs', 'serverRev');
    await _addColumnIfMissing(db, 'water_logs', 'loggedByUserId');

    await _createV4Tables(db);
  }

  Future<void> _createV4Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_state (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        mode TEXT NOT NULL DEFAULT 'offline',
        userId TEXT,
        email TEXT,
        displayName TEXT,
        deviceId TEXT,
        timezoneId TEXT NOT NULL DEFAULT 'UTC',
        lastCursorRev INTEGER NOT NULL DEFAULT 0,
        lastSyncedAtMs INTEGER,
        syncPaused INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.insert(
      'sync_state',
      {'id': 1, 'mode': 'offline', 'timezoneId': 'UTC', 'lastCursorRev': 0, 'syncPaused': 0},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        id TEXT PRIMARY KEY,
        idempotencyKey TEXT NOT NULL UNIQUE,
        ownerUserId TEXT NOT NULL,
        entityType TEXT NOT NULL,
        entityId TEXT,
        httpMethod TEXT NOT NULL,
        endpointPath TEXT NOT NULL,
        payloadJson TEXT NOT NULL,
        expectedRev INTEGER,
        attempts INTEGER NOT NULL DEFAULT 0,
        nextRetryMs INTEGER NOT NULL,
        lastError TEXT,
        createdAtMs INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_retry ON sync_outbox (nextRetryMs)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_owner ON sync_outbox (ownerUserId)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_conflicts (
        id TEXT PRIMARY KEY,
        ownerUserId TEXT NOT NULL,
        entityType TEXT NOT NULL,
        entityId TEXT NOT NULL,
        localDraftJson TEXT NOT NULL,
        serverSnapshotJson TEXT NOT NULL,
        serverRev INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'open',
        createdAtMs INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_conflicts_status ON sync_conflicts (status, createdAtMs)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_diagnostic_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tsMs INTEGER NOT NULL,
        category TEXT NOT NULL,
        statusCode INTEGER,
        summary TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_links (
        id TEXT PRIMARY KEY,
        ownerUserId TEXT NOT NULL,
        partnerUserId TEXT NOT NULL,
        direction TEXT NOT NULL,
        peerDisplayName TEXT NOT NULL,
        peerTimezoneId TEXT NOT NULL DEFAULT 'UTC',
        status TEXT NOT NULL,
        applyMode TEXT NOT NULL DEFAULT 'propose',
        scopesJson TEXT NOT NULL,
        alertPrefsJson TEXT NOT NULL,
        receiverPriority TEXT NOT NULL DEFAULT 'standard',
        receiverMuted INTEGER NOT NULL DEFAULT 0,
        quietStartHhmm TEXT,
        quietEndHhmm TEXT,
        lastCursorRev INTEGER NOT NULL DEFAULT 0,
        updatedAtMs INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_links_owner ON partner_links (ownerUserId)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_cache_medicines (
        ownerUserId TEXT NOT NULL,
        id TEXT NOT NULL,
        linkId TEXT NOT NULL,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        format TEXT NOT NULL,
        scheduledTime TEXT NOT NULL,
        foodTiming TEXT NOT NULL,
        frequency TEXT NOT NULL,
        currentStock INTEGER NOT NULL,
        refillThreshold INTEGER NOT NULL,
        totalQuantity INTEGER NOT NULL,
        isActive INTEGER NOT NULL,
        isCritical INTEGER NOT NULL DEFAULT 0,
        instructions TEXT DEFAULT '',
        createdAtMs INTEGER NOT NULL,
        updatedAtMs INTEGER NOT NULL,
        deletedAtMs INTEGER,
        serverRev INTEGER NOT NULL,
        lastModifiedByUserId TEXT NOT NULL,
        PRIMARY KEY (ownerUserId, id),
        FOREIGN KEY (linkId) REFERENCES partner_links(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_meds_rev ON partner_cache_medicines (ownerUserId, serverRev)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_cache_dose_logs (
        ownerUserId TEXT NOT NULL,
        id TEXT NOT NULL,
        linkId TEXT NOT NULL,
        medicineId TEXT NOT NULL,
        medicineName TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        action TEXT NOT NULL,
        scheduledSlotMs INTEGER,
        timestampMs INTEGER NOT NULL,
        notes TEXT,
        loggedByUserId TEXT NOT NULL,
        stockDelta INTEGER NOT NULL DEFAULT 0,
        serverRev INTEGER NOT NULL,
        createdAtMs INTEGER NOT NULL,
        deletedAtMs INTEGER,
        PRIMARY KEY (ownerUserId, id),
        FOREIGN KEY (linkId) REFERENCES partner_links(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_dose_logs_ts ON partner_cache_dose_logs (ownerUserId, timestampMs)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_cache_water_logs (
        ownerUserId TEXT NOT NULL,
        id TEXT NOT NULL,
        linkId TEXT NOT NULL,
        amountMl INTEGER NOT NULL,
        timestampMs INTEGER NOT NULL,
        mealContext TEXT NOT NULL,
        loggedByUserId TEXT NOT NULL,
        serverRev INTEGER NOT NULL,
        createdAtMs INTEGER NOT NULL,
        deletedAtMs INTEGER,
        PRIMARY KEY (ownerUserId, id),
        FOREIGN KEY (linkId) REFERENCES partner_links(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_water_logs_ts ON partner_cache_water_logs (ownerUserId, timestampMs)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_cache_hydration_profiles (
        ownerUserId TEXT PRIMARY KEY,
        linkId TEXT NOT NULL,
        bodyWeightKg REAL NOT NULL,
        calorieTarget INTEGER NOT NULL,
        activityLevel TEXT NOT NULL,
        wakeTime TEXT NOT NULL,
        sleepTime TEXT NOT NULL,
        breakfastTime TEXT NOT NULL,
        lunchTime TEXT NOT NULL,
        dinnerTime TEXT NOT NULL,
        pauseBeforeMealMinutes INTEGER NOT NULL DEFAULT 30,
        pauseAfterMealMinutes INTEGER NOT NULL DEFAULT 45,
        customTargetWaterMl INTEGER,
        timezoneId TEXT NOT NULL DEFAULT 'UTC',
        serverRev INTEGER NOT NULL,
        lastModifiedByUserId TEXT NOT NULL,
        updatedAtMs INTEGER NOT NULL,
        FOREIGN KEY (linkId) REFERENCES partner_links(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_proposals (
        id TEXT PRIMARY KEY,
        ownerUserId TEXT NOT NULL,
        proposedByUserId TEXT NOT NULL,
        proposerDisplayName TEXT NOT NULL,
        entityType TEXT NOT NULL,
        entityId TEXT,
        action TEXT NOT NULL,
        baseRev INTEGER,
        payloadJson TEXT NOT NULL,
        status TEXT NOT NULL,
        expiresAtMs INTEGER NOT NULL,
        createdAtMs INTEGER NOT NULL,
        updatedAtMs INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_proposals_owner ON partner_proposals (ownerUserId, status)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS partner_alerts (
        id TEXT PRIMARY KEY,
        ownerUserId TEXT NOT NULL,
        linkId TEXT,
        alertType TEXT NOT NULL,
        entityId TEXT,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        redactedBody TEXT NOT NULL,
        deliveredAtMs INTEGER,
        readAtMs INTEGER,
        createdAtMs INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_partner_alerts_created ON partner_alerts (createdAtMs)',
    );
  }
}
