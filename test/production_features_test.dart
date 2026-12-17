import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/backup_service.dart';
import 'package:jal_aushadhi/data/services/clinical_report_service.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Production Features & Clinical Adherence Tests', () {
    test('Medicine model computes critical flag, low stock, and estimated days left', () {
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
      expect(medDaily.estimatedDaysLeft, equals(10));

      // Stock drops below threshold
      final lowStockDaily = medDaily.copyWith(currentStock: 5);
      expect(lowStockDaily.isLowStock, isTrue);
      expect(lowStockDaily.estimatedDaysLeft, equals(5));

      // Weekday medicine (5 doses/week -> factor 7/5)
      final medWeekdays = medDaily.copyWith(
        currentStock: 10,
        frequency: 'weekdays',
      );
      expect(medWeekdays.estimatedDaysLeft, equals(14));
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
      LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);

      // 1. Export vault with metadata details
      final exportDetails = await BackupService.instance.exportVaultWithDetails();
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
      final validResult = await BackupService.instance.restoreVault(
        exportDetails.jsonString,
        onProgress: (step, prog) {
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
      await NotificationService.instance.showVaultNotification(
        title: 'vault backup exported',
        body: 'test notification',
      );

      // 4. Tamper with payload -> checksum verification fails
      final tamperedEnvelope = Map<String, dynamic>.from(decoded);
      tamperedEnvelope['payload'] = '${decoded['payload']} /* tampered */';
      final tamperedJson = json.encode(tamperedEnvelope);

      final tamperedResult = await BackupService.instance.restoreVault(tamperedJson);
      expect(tamperedResult.success, isFalse);
      expect(tamperedResult.message, contains('integrity error: checksum verification failed'));
    });

    test('ClinicalReportService compiles doctor adherence summary PDF cleanly offline', () async {
      LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);

      final meds = await LocalDbService.instance.getMedicines();
      final doseLogs = await LocalDbService.instance.getDoseLogs();
      const settings = UserSettings();
      final adherence = {'score': 95, 'taken': 20, 'snoozed': 1, 'skipped': 0};

      final pdfDoc = await ClinicalReportService.instance.generatePdf(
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
      // 1. Success path
      final successAuth = FakeLocalAuthentication(deviceSupported: true, authResult: true);
      final serviceSuccess = BiometricService(auth: successAuth);
      expect(await serviceSuccess.isAvailable(), isTrue);
      expect(await serviceSuccess.authenticate(), isTrue);

      // 2. Rejection path (user cancels or biometric mismatch)
      final rejectAuth = FakeLocalAuthentication(deviceSupported: true, authResult: false);
      final serviceReject = BiometricService(auth: rejectAuth);
      expect(await serviceReject.isAvailable(), isTrue);
      expect(await serviceReject.authenticate(), isFalse);

      // 3. Sensor error / exception -> must fail securely (return false, not unlock)
      final errorAuth = FakeLocalAuthentication(deviceSupported: true, throwOnAuth: true);
      final serviceError = BiometricService(auth: errorAuth);
      expect(await serviceError.authenticate(), isFalse);

      // 4. Hardware unsupported
      final unsupportedAuth = FakeLocalAuthentication(deviceSupported: false, checkBiometrics: false);
      final serviceUnsupported = BiometricService(auth: unsupportedAuth);
      expect(await serviceUnsupported.isAvailable(), isFalse);
      expect(await serviceUnsupported.authenticate(), isFalse);
    });
  });
}

class FakeLocalAuthentication extends Fake implements LocalAuthentication {
  final bool deviceSupported;
  final bool checkBiometrics;
  final bool authResult;
  final bool throwOnAuth;

  FakeLocalAuthentication({
    this.deviceSupported = true,
    this.checkBiometrics = true,
    this.authResult = true,
    this.throwOnAuth = false,
  });

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> get canCheckBiometrics async => checkBiometrics;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const <AuthMessages>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    if (throwOnAuth) {
      throw Exception('Biometric sensor error: hardware timeout');
    }
    return authResult;
  }
}

