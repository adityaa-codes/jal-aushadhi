import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../../../core/platform/runtime_platform.dart';
import 'database_schema_migrator.dart';

/// Serializes SQLite connection lifecycle, platform FFI init, and desktop path migration.
class DatabaseConnectionManager {
  DatabaseConnectionManager({
    this.dbPathOverride,
    required DatabaseSchemaMigrator migrator,
  }) : _migrator = migrator;

  static const String databaseFileName = 'jal_aushadhi.db';
  static bool _ffiInitialized = false;

  final DatabaseSchemaMigrator _migrator;
  String? dbPathOverride;
  Database? _db;
  Future<void>? _lifecycleLock;
  void Function()? onResetState;

  /// Initializes `sqflite_common_ffi` at most once on native desktop platforms.
  static void ensureDesktopSqliteInitialized() {
    if (_ffiInitialized) return;
    if (!kIsWeb && RuntimePlatform.isDesktop) {
      sqfliteFfiInit();
      if (databaseFactory != databaseFactoryFfi) {
        databaseFactory = databaseFactoryFfi;
      }
      _ffiInitialized = true;
    }
  }

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final previous = _lifecycleLock ?? Future<void>.value();
    final completer = Completer<void>();
    _lifecycleLock = completer.future;
    return previous
        .catchError((_) {})
        .then((_) => action())
        .whenComplete(() {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });
  }

  /// Opens or returns the active SQLite handle, serialized against concurrent opens/closes.
  Future<Database> get database {
    if (_db != null && _db!.isOpen) {
      return Future<Database>.value(_db!);
    }
    return _synchronized(() async {
      if (_db != null && _db!.isOpen) {
        return _db!;
      }
      final opened = await _initDatabase();
      _db = opened;
      return opened;
    });
  }

  /// Closes any open database handle cleanly after waiting for in-flight open operations.
  Future<void> closeDatabase() {
    return _synchronized(() async {
      final db = _db;
      _db = null;
      onResetState?.call();
      if (db != null && db.isOpen) {
        await db.close();
      }
    });
  }

  /// Clears cached connection state for deterministic test teardown and path injection.
  void resetForTest({String? customPath}) {
    _db = null;
    dbPathOverride = customPath;
    onResetState?.call();
  }

  /// Resolves the database path using application support storage on desktop and
  /// documents storage on mobile, migrating legacy desktop files when needed.
  static Future<String> resolveDatabasePath({String? overridePath}) async {
    if (overridePath != null) return overridePath;
    if (kIsWeb) {
      throw UnsupportedError('Local SQLite storage is not supported on Flutter Web.');
    }

    if (RuntimePlatform.isDesktop) {
      final supportDir = await getApplicationSupportDirectory();
      await supportDir.create(recursive: true);
      final targetPath = p.join(supportDir.path, databaseFileName);
      await _migrateLegacyDesktopDbIfNeeded(targetPath);
      return targetPath;
    }

    final docDir = await getApplicationDocumentsDirectory();
    return p.join(docDir.path, databaseFileName);
  }

  static Future<void> _migrateLegacyDesktopDbIfNeeded(String targetPath) async {
    if (await File(targetPath).exists()) return;
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final legacyPath = p.join(docDir.path, databaseFileName);
      final legacyFile = File(legacyPath);
      if (!await legacyFile.exists()) return;

      await legacyFile.copy(targetPath);
      for (final suffix in const ['-wal', '-shm']) {
        final sidecar = File('$legacyPath$suffix');
        if (await sidecar.exists()) {
          await sidecar.copy('$targetPath$suffix');
        }
      }

      await legacyFile.delete();
      for (final suffix in const ['-wal', '-shm']) {
        final sidecar = File('$legacyPath$suffix');
        if (await sidecar.exists()) {
          await sidecar.delete();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Legacy desktop DB migration skipped: $e');
      }
    }
  }

  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      throw UnsupportedError('Local SQLite storage is not supported on Flutter Web.');
    }
    ensureDesktopSqliteInitialized();
    final dbPath = await resolveDatabasePath(overridePath: dbPathOverride);

    return openDatabase(
      dbPath,
      version: DatabaseSchemaMigrator.databaseVersion,
      onConfigure: _migrator.configure,
      onCreate: (db, version) => _migrator.createSchema(db),
      onUpgrade: _migrator.upgradeSchema,
    );
  }
}
