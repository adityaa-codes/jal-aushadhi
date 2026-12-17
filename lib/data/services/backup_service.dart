import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'local_db_service.dart';

class BackupResult {
  final bool success;
  final String message;
  final String? payload;
  final int medicineCount;
  final int doseLogCount;
  final int waterLogCount;
  final String? checksum;

  const BackupResult({
    required this.success,
    required this.message,
    this.payload,
    this.medicineCount = 0,
    this.doseLogCount = 0,
    this.waterLogCount = 0,
    this.checksum,
  });
}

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

class BackupService {
  static final BackupService instance = BackupService._();
  BackupService._();

  /// Exports the entire SQLite database into an integrity-verified JSON envelope with full metadata
  Future<VaultExportDetails> exportVaultWithDetails() async {
    final rawDbJson = await LocalDbService.instance.exportJsonBackup();
    final checksum = sha256.convert(utf8.encode(rawDbJson)).toString();
    final now = DateTime.now();

    final decoded = json.decode(rawDbJson) as Map<String, dynamic>;
    final medCount = (decoded['medicines'] as List?)?.length ?? 0;
    final doseCount = (decoded['dose_logs'] as List?)?.length ?? 0;
    final waterCount = (decoded['water_logs'] as List?)?.length ?? 0;

    final envelope = {
      'schema': 'jal_aushadhi_integrity_v1',
      'exportedAt': now.toIso8601String(),
      'checksum': checksum,
      'payload': rawDbJson,
    };

    final jsonString = const JsonEncoder.withIndent('  ').convert(envelope);
    final stamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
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

  /// Exports the entire SQLite database into an integrity-verified JSON envelope
  Future<String> exportVault() async {
    final details = await exportVaultWithDetails();
    return details.jsonString;
  }

  /// Restores a vault backup, strictly verifying SHA-256 checksum integrity with optional progress callbacks
  Future<BackupResult> restoreVault(
    String input, {
    void Function(String step, double progress)? onProgress,
  }) async {
    onProgress?.call('reading & validating backup format...', 0.15);
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const BackupResult(success: false, message: 'empty backup payload');
    }

    try {
      final decoded = json.decode(trimmed);

      // Check if wrapped in integrity envelope
      if (decoded is Map<String, dynamic> && decoded.containsKey('schema')) {
        onProgress?.call('verifying integrity envelope schema...', 0.35);
        final schema = decoded['schema'];
        if (schema != 'jal_aushadhi_integrity_v1') {
          return BackupResult(
            success: false,
            message: 'unsupported schema version: $schema',
          );
        }

        if (decoded['checksum'] is! String || decoded['payload'] is! String) {
          return const BackupResult(
            success: false,
            message: 'invalid envelope structure: missing or invalid checksum/payload',
          );
        }

        final expectedChecksum = decoded['checksum'] as String;
        final rawPayload = decoded['payload'] as String;

        if (expectedChecksum.trim().isEmpty || rawPayload.trim().isEmpty) {
          return const BackupResult(
            success: false,
            message: 'integrity error: checksum or payload is empty',
          );
        }

        onProgress?.call('verifying sha-256 cryptographic checksum...', 0.55);
        // Verify SHA-256 hash
        final actualChecksum = sha256.convert(utf8.encode(rawPayload)).toString();
        if (expectedChecksum.toLowerCase() != actualChecksum.toLowerCase()) {
          return const BackupResult(
            success: false,
            message: 'integrity error: checksum verification failed. file may be corrupted.',
          );
        }

        onProgress?.call('parsing tables & verifying integrity...', 0.75);
        final payloadMap = json.decode(rawPayload) as Map<String, dynamic>;
        final medCount = (payloadMap['medicines'] as List?)?.length ?? 0;
        final doseCount = (payloadMap['dose_logs'] as List?)?.length ?? 0;
        final waterCount = (payloadMap['water_logs'] as List?)?.length ?? 0;

        onProgress?.call('writing database tables in atomic transaction...', 0.90);
        final ok = await LocalDbService.instance.restoreJsonBackup(rawPayload);
        if (ok) {
          onProgress?.call('vault restore complete', 1.0);
          return BackupResult(
            success: true,
            message: 'verified & restored cleanly (sha-256 match)',
            medicineCount: medCount,
            doseLogCount: doseCount,
            waterLogCount: waterCount,
            checksum: actualChecksum,
          );
        } else {
          return const BackupResult(
            success: false,
            message: 'database transaction failed during restore',
          );
        }
      }

      // Backward compatibility: raw JSON format
      onProgress?.call('verifying legacy payload format...', 0.50);
      final rawMap = decoded is Map<String, dynamic> ? decoded : null;
      final medCount = rawMap != null ? ((rawMap['medicines'] as List?)?.length ?? 0) : 0;
      final doseCount = rawMap != null ? ((rawMap['dose_logs'] as List?)?.length ?? 0) : 0;
      final waterCount = rawMap != null ? ((rawMap['water_logs'] as List?)?.length ?? 0) : 0;

      onProgress?.call('restoring legacy records in transaction...', 0.85);
      final ok = await LocalDbService.instance.restoreJsonBackup(trimmed);
      if (ok) {
        onProgress?.call('legacy restore complete', 1.0);
        return BackupResult(
          success: true,
          message: 'restored legacy backup successfully',
          medicineCount: medCount,
          doseLogCount: doseCount,
          waterLogCount: waterCount,
        );
      } else {
        return const BackupResult(
          success: false,
          message: 'invalid backup structure',
        );
      }
    } catch (e) {
      debugPrint('Backup restore exception: $e');
      return BackupResult(success: false, message: 'json syntax error: $e');
    }
  }
}
