import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Production Features & Clinical Adherence Tests', () {
    test('Medicine model computes critical flag and low-stock warning state', () {
      final medDaily = Medicine(
        id: 'med-1',
        name: 'metformin',
        dosage: '500',
        scheduledTime: '08:00',
        currentStock: 10,
        refillThreshold: 7,
        frequency: 'daily',
        isCritical: true,
        createdAt: DateTime.now(),
      );

      expect(medDaily.isCritical, isTrue);
      expect(medDaily.isLowStock, isFalse);

      final lowStockDaily = medDaily.copyWith(currentStock: 5);
      expect(lowStockDaily.isLowStock, isTrue);
    });

    test('UserSettings model supports biometricLockEnabled and autoRescheduleOnBoot', () {
      const defaultSettings = UserSettings();
      expect(defaultSettings.biometricLockEnabled, isFalse);
      expect(defaultSettings.autoRescheduleOnBoot, isTrue);

      final secured = defaultSettings.copyWith(biometricLockEnabled: true);
      expect(secured.biometricLockEnabled, isTrue);

      final map = secured.toMap();
      expect(map['biometricLockEnabled'], equals(1));
      expect(map['autoRescheduleOnBoot'], equals(1));

      final restored = UserSettings.fromMap(map);
      expect(restored.biometricLockEnabled, isTrue);
      expect(restored.autoRescheduleOnBoot, isTrue);
    });

    test('BackupService exports vault with SHA-256 and validates integrity on restore', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));

      // 1. Export vault with metadata details
      final exportDetails = await deps.backupService.exportVaultWithDetails();
      expect(exportDetails.jsonString.isNotEmpty, isTrue);
      expect(exportDetails.fileName, startsWith('jal_aushadhi_vault_'));
      expect(exportDetails.fileName, endsWith('.json'));
      expect(exportDetails.byteLength, greaterThan(0));
      expect(exportDetails.checksum, isNotEmpty);
      expect(exportDetails.medicineCount, greaterThanOrEqualTo(0));

      final decoded = json.decode(exportDetails.jsonString) as Map<String, dynamic>;
      expect(decoded['schema'], equals('jal_aushadhi_integrity_v1'));
      expect(decoded['checksum'], equals(exportDetails.checksum));
      expect(decoded['payload'], isNotNull);

      // 2. Restore untouched vault with progress callback -> succeeds with granular counts
      final progressSteps = <String>[];
      final progressValues = <double>[];
      final validResult = await deps.backupService.restoreVault(
        exportDetails.jsonString,
        onProgress: (String step, double prog) {
          progressSteps.add(step);
          progressValues.add(prog);
        },
      );

      expect(validResult.success, isTrue);
      expect(validResult.message, contains('sha-256 match'));
      expect(validResult.checksum, equals(exportDetails.checksum));
      expect(validResult.medicineCount, equals(exportDetails.medicineCount));
      expect(progressSteps, isNotEmpty);
      expect(progressValues.last, equals(1.0));

      // 3. Vault notification triggers without error
      await deps.notificationService.showVaultNotification(
        title: 'vault backup exported',
        body: 'test notification',
      );

      // 4. Tamper with payload -> checksum verification fails
      final tamperedEnvelope = Map<String, dynamic>.from(decoded);
      tamperedEnvelope['payload'] = '${decoded['payload']} /* tampered */';
      final tamperedJson = json.encode(tamperedEnvelope);

      final tamperedResult = await deps.backupService.restoreVault(tamperedJson);
      expect(tamperedResult.success, isFalse);
      expect(tamperedResult.message, contains('integrity error: checksum verification failed'));
    });

    test('ClinicalReportService compiles doctor adherence summary PDF cleanly offline', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));

      final meds = await deps.dbService.getMedicines();
      final doseLogs = await deps.dbService.getDoseLogs();
      const settings = UserSettings();
      final adherence = {'score': 95, 'taken': 20, 'snoozed': 1, 'skipped': 0};

      final pdfDoc = await deps.clinicalReportService.generatePdf(
        medicines: meds,
        doseLogs: doseLogs,
        adherence: adherence,
        settings: settings,
      );

      final bytes = await pdfDoc.save();
      expect(bytes.isNotEmpty, isTrue);
      // Valid PDF begins with %PDF header
      final header = String.fromCharCodes(bytes.take(4));
      expect(header, equals('%PDF'));
    });

    test('BiometricService authenticates correctly and fails securely on rejection or error', () async {
      final successAuth = FakeTestLocalAuthentication(deviceSupported: true, authResult: true);
      final serviceSuccess = BiometricService(auth: successAuth);
      expect(await serviceSuccess.isAvailable(), isTrue);
      expect(await serviceSuccess.authenticate(), isTrue);

      final rejectAuth = FakeTestLocalAuthentication(deviceSupported: true, authResult: false);
      final serviceReject = BiometricService(auth: rejectAuth);
      expect(await serviceReject.isAvailable(), isTrue);
      expect(await serviceReject.authenticate(), isFalse);

      final errorAuth = FakeTestLocalAuthentication(deviceSupported: true, throwOnAuth: true);
      final serviceError = BiometricService(auth: errorAuth);
      expect(await serviceError.authenticate(), isFalse);

      final unsupportedAuth = FakeTestLocalAuthentication(deviceSupported: false, checkBiometrics: false);
      final serviceUnsupported = BiometricService(auth: unsupportedAuth);
      expect(await serviceUnsupported.isAvailable(), isFalse);
      expect(await serviceUnsupported.authenticate(), isFalse);
    });
  });
}

