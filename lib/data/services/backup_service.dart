import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'local_db_service.dart';

/// Result returned after restoring a vault JSON backup envelope.
class BackupResult {
  final bool success;
  final String message;
  final int medicineCount;
  final int doseLogCount;
  final int waterLogCount;
  final String? checksum;

  const BackupResult({
    required this.success,
    required this.message,
    this.medicineCount = 0,
    this.doseLogCount = 0,
    this.waterLogCount = 0,
    this.checksum,
  });
}

/// Exported backup envelope content and integrity metadata.
class VaultExportDetails {
  final String jsonString;
  final String checksum;
  final String fileName;
  final int byteLength;
  final int medicineCount;
  final int doseLogCount;
  final int waterLogCount;
  final DateTime exportedAt;

  const VaultExportDetails({
    required this.jsonString,
    required this.checksum,
    required this.fileName,
    required this.byteLength,
    required this.medicineCount,
    required this.doseLogCount,
    required this.waterLogCount,
    required this.exportedAt,
  });
}

/// Serializes and restores SHA-256 verified vault backup envelopes.
class BackupService {
  static const String currentSchema = 'jal_aushadhi_integrity_v1';
  static const List<String> _tableKeys = [
    'medicines',
    'dose_logs',
    'water_logs',
    'user_settings',
  ];

  final LocalDbService _db;

  BackupService({required LocalDbService dbService}) : _db = dbService;

  /// Exports the entire SQLite database into an integrity-verified JSON envelope.
  Future<VaultExportDetails> exportVaultWithDetails() async {
    final rawDbJson = await _db.exportJsonBackup();
    final normalizedRaw = rawDbJson.replaceAll('\r\n', '\n');
    final checksum = sha256.convert(utf8.encode(normalizedRaw)).toString();
    final now = DateTime.now();

    final decoded = json.decode(normalizedRaw) as Map<String, dynamic>;
    final medCount = (decoded['medicines'] as List?)?.length ?? 0;
    final doseCount = (decoded['dose_logs'] as List?)?.length ?? 0;
    final waterCount = (decoded['water_logs'] as List?)?.length ?? 0;

    final envelope = {
      'schema': currentSchema,
      'exportedAt': now.toIso8601String(),
      'checksum': checksum,
      'payload': normalizedRaw,
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(envelope);
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final fileName = 'jal_aushadhi_vault_$stamp.json';

    return VaultExportDetails(
      jsonString: jsonString,
      checksum: checksum,
      fileName: fileName,
      byteLength: utf8.encode(jsonString).length,
      medicineCount: medCount,
      doseLogCount: doseCount,
      waterLogCount: waterCount,
      exportedAt: now,
    );
  }

  /// Exports the vault as formatted JSON text.
  Future<String> exportVault() async {
    final details = await exportVaultWithDetails();
    return details.jsonString;
  }

  /// Restores a vault backup, verifying SHA-256 integrity and typed table structure.
  ///
  /// When [isOnlineMode] is true, full-replace restore is blocked (Q16). Use [mergeVault] instead.
  Future<BackupResult> restoreVault(
    String input, {
    bool isOnlineMode = false,
    void Function(String step, double progress)? onProgress,
  }) async {
    if (isOnlineMode) {
      return const BackupResult(
        success: false,
        message: 'full replace restore is blocked in partner mode. use merge missing records or switch offline first.',
      );
    }
    onProgress?.call('reading & validating backup format...', 0.15);
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const BackupResult(success: false, message: 'empty backup payload');
    }

    final Object? decoded;
    try {
      decoded = json.decode(trimmed);
    } on FormatException catch (e) {
      return BackupResult(success: false, message: 'json syntax error: ${e.message}');
    }

    if (decoded is! Map<String, dynamic> || !decoded.containsKey('schema')) {
      return const BackupResult(
        success: false,
        message: 'integrity error: missing backup envelope schema and sha-256 checksum',
      );
    }

    onProgress?.call('verifying integrity envelope schema...', 0.35);
    final schemaResult = _extractEnvelope(decoded);
    if (schemaResult case final BackupResult errorResult) {
      return errorResult;
    }

    final envelope = schemaResult as ({String checksum, String payload});

    onProgress?.call('verifying sha-256 cryptographic checksum...', 0.55);
    final matchedChecksum = _verifyPayloadChecksum(
      rawPayload: envelope.payload,
      expectedChecksum: envelope.checksum,
    );
    if (matchedChecksum == null) {
      return const BackupResult(
        success: false,
        message: 'integrity error: checksum verification failed. file may be corrupted.',
      );
    }

    onProgress?.call('parsing tables & verifying integrity...', 0.75);
    final normalizedPayload = envelope.payload.replaceAll('\r\n', '\n');
    final Object? payloadDecoded;
    try {
      payloadDecoded = json.decode(normalizedPayload);
    } on FormatException catch (e) {
      return BackupResult(
        success: false,
        message: 'invalid backup structure: json syntax error in payload (${e.message})',
      );
    }

    if (payloadDecoded is! Map<String, dynamic>) {
      return const BackupResult(
        success: false,
        message: 'invalid backup structure: payload is not a json object',
      );
    }

    final tableError = _validatePayloadTables(payloadDecoded);
    if (tableError != null) {
      return BackupResult(success: false, message: tableError);
    }

    final medCount = (payloadDecoded['medicines'] as List<dynamic>?)?.length ?? 0;
    final doseCount = (payloadDecoded['dose_logs'] as List<dynamic>?)?.length ?? 0;
    final waterCount = (payloadDecoded['water_logs'] as List<dynamic>?)?.length ?? 0;

    onProgress?.call('writing database tables in atomic transaction...', 0.90);
    try {
      final ok = await _db.restoreJsonBackup(normalizedPayload);
      if (ok) {
        onProgress?.call('vault restore complete', 1.0);
        return BackupResult(
          success: true,
          message: 'verified & restored cleanly (sha-256 match)',
          medicineCount: medCount,
          doseLogCount: doseCount,
          waterLogCount: waterCount,
          checksum: matchedChecksum,
        );
      }
      return const BackupResult(
        success: false,
        message: 'database transaction failed during restore',
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Backup restore exception: $e');
      }
      return BackupResult(
        success: false,
        message: 'database transaction failed during restore: $e',
      );
    }
  }

  /// Merges missing records from a SHA-256 verified backup without deleting synced rows (Q16).
  Future<BackupResult> mergeVault(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const BackupResult(success: false, message: 'empty backup payload');
    }
    final Object? decoded;
    try {
      decoded = json.decode(trimmed);
    } on FormatException catch (e) {
      return BackupResult(success: false, message: 'json syntax error: ${e.message}');
    }
    if (decoded is! Map<String, dynamic> || !decoded.containsKey('schema')) {
      return const BackupResult(
        success: false,
        message: 'integrity error: missing backup envelope schema and sha-256 checksum',
      );
    }
    final schemaResult = _extractEnvelope(decoded);
    if (schemaResult case final BackupResult errorResult) {
      return errorResult;
    }
    final envelope = schemaResult as ({String checksum, String payload});
    final matchedChecksum = _verifyPayloadChecksum(
      rawPayload: envelope.payload,
      expectedChecksum: envelope.checksum,
    );
    if (matchedChecksum == null) {
      return const BackupResult(
        success: false,
        message: 'integrity error: checksum verification failed. file may be corrupted.',
      );
    }
    final normalizedPayload = envelope.payload.replaceAll('\r\n', '\n');
    final Object? payloadDecoded;
    try {
      payloadDecoded = json.decode(normalizedPayload);
    } on FormatException catch (e) {
      return BackupResult(
        success: false,
        message: 'invalid backup structure: json syntax error in payload (${e.message})',
      );
    }
    if (payloadDecoded is! Map<String, dynamic>) {
      return const BackupResult(
        success: false,
        message: 'invalid backup structure: payload is not a json object',
      );
    }
    final tableError = _validatePayloadTables(payloadDecoded);
    if (tableError != null) {
      return BackupResult(success: false, message: tableError);
    }
    final merged = await _db.mergeJsonBackup(normalizedPayload);
    return BackupResult(
      success: true,
      message: 'merged missing records cleanly (sha-256 match)',
      medicineCount: merged.medicinesAdded,
      doseLogCount: merged.doseLogsAdded,
      waterLogCount: merged.waterLogsAdded,
      checksum: matchedChecksum,
    );
  }

  Object _extractEnvelope(Map<String, dynamic> decoded) {
    return switch (decoded) {
      {'schema': final String schema} when schema != currentSchema => BackupResult(
          success: false,
          message: 'unsupported schema version: $schema',
        ),
      {'schema': currentSchema, 'checksum': final String checksum, 'payload': final String payload}
          when checksum.trim().isEmpty || payload.trim().isEmpty =>
        const BackupResult(
          success: false,
          message: 'integrity error: checksum or payload is empty',
        ),
      {'schema': currentSchema, 'checksum': final String checksum, 'payload': final String payload} =>
        (checksum: checksum, payload: payload),
      _ when decoded['schema'] != currentSchema => BackupResult(
          success: false,
          message: 'unsupported schema version: ${decoded['schema']}',
        ),
      _ => const BackupResult(
          success: false,
          message: 'invalid envelope structure: missing or invalid checksum/payload',
        ),
    };
  }

  String? _verifyPayloadChecksum({
    required String rawPayload,
    required String expectedChecksum,
  }) {
    final normalizedExpected = expectedChecksum.trim().toLowerCase();
    final exactChecksum = sha256.convert(utf8.encode(rawPayload)).toString();
    if (exactChecksum == normalizedExpected) {
      return exactChecksum;
    }

    final lfNormalized = rawPayload.replaceAll('\r\n', '\n');
    if (lfNormalized != rawPayload) {
      final lfChecksum = sha256.convert(utf8.encode(lfNormalized)).toString();
      if (lfChecksum == normalizedExpected) {
        return lfChecksum;
      }
    }
    return null;
  }

  String? _validatePayloadTables(Map<String, dynamic> payload) {
    if (!_tableKeys.any(payload.containsKey)) {
      return 'invalid backup structure: payload contains no recognized vault tables';
    }
    for (final key in _tableKeys) {
      if (!payload.containsKey(key)) continue;
      final value = payload[key];
      if (value is! List<dynamic>) {
        return "invalid backup structure: '$key' must be a list of objects";
      }
      for (int i = 0; i < value.length; i++) {
        if (value[i] is! Map<String, dynamic>) {
          return "invalid backup structure: '$key[$i]' must be a json object";
        }
      }
    }
    return null;
  }
}
