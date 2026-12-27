import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('UserSettings Domain Model Tests', () {
    test('default settings hasCompletedOnboarding is false and id is 1', () {
      const settings = UserSettings();
      expect(settings.hasCompletedOnboarding, isFalse);
      expect(settings.id, equals(1));
    });

    test('copyWith properly updates hasCompletedOnboarding and preserves all fields', () {
      const settings = UserSettings(bodyWeightKg: 72.5);
      final updated = settings.copyWith(hasCompletedOnboarding: true);

      expect(updated.hasCompletedOnboarding, isTrue);
      expect(updated.bodyWeightKg, equals(72.5));
      expect(updated.calorieTarget, equals(2100));
      expect(updated.wakeTime, equals('07:00'));
      expect(updated.sleepTime, equals('23:00'));
      expect(updated.breakfastTime, equals('08:00'));
      expect(updated.lunchTime, equals('13:00'));
      expect(updated.dinnerTime, equals('20:00'));
      expect(updated.pauseBeforeMealMinutes, equals(30));
      expect(updated.pauseAfterMealMinutes, equals(45));
      expect(updated.soundEnabled, isTrue);
      expect(updated.hapticsEnabled, isTrue);
      expect(updated.themeMode, equals('system'));
      expect(updated.biometricLockEnabled, isFalse);
      expect(updated.autoRescheduleOnBoot, isTrue);
    });

    test('toMap and fromMap serialize and deserialize hasCompletedOnboarding correctly', () {
      const settings = UserSettings(hasCompletedOnboarding: true, bodyWeightKg: 80.0);
      final map = settings.toMap();

      expect(map['hasCompletedOnboarding'], equals(1));
      expect(map['id'], equals(1));
      expect(map['bodyWeightKg'], equals(80.0));

      final deserialized = UserSettings.fromMap(map);
      expect(deserialized.hasCompletedOnboarding, isTrue);
      expect(deserialized.bodyWeightKg, equals(80.0));
      expect(deserialized.id, equals(1));
    });

    test('fromMap handles missing or 0 hasCompletedOnboarding gracefully as false', () {
      final mapWithoutOnboarding = {
        'bodyWeightKg': 65.0,
        'calorieTarget': 2000,
      };
      final deserialized = UserSettings.fromMap(mapWithoutOnboarding);
      expect(deserialized.hasCompletedOnboarding, isFalse);
      expect(deserialized.id, equals(1));

      final mapWithZero = {
        'bodyWeightKg': 65.0,
        'hasCompletedOnboarding': 0,
      };
      final deserializedZero = UserSettings.fromMap(mapWithZero);
      expect(deserializedZero.hasCompletedOnboarding, isFalse);
    });

    test('equality, hashCode and toString reflect hasCompletedOnboarding', () {
      const s1 = UserSettings(hasCompletedOnboarding: false);
      const s2 = UserSettings(hasCompletedOnboarding: false);
      const s3 = UserSettings(hasCompletedOnboarding: true);

      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
      expect(s1, isNot(equals(s3)));

      expect(s3.toString(), contains('hasCompletedOnboarding: true'));
      expect(s1.toString(), contains('hasCompletedOnboarding: false'));
    });
  });

  group('LocalDbService Onboarding & Clean Slate Database Tests', () {
    test('user_settings schema includes hasCompletedOnboarding column', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final db = await deps.dbService.database;
      final columns = await db.rawQuery("PRAGMA table_info(user_settings)");
      final colNames = columns.map((c) => c['name'] as String).toSet();

      expect(colNames, contains('hasCompletedOnboarding'));
    });

    test('initializeCleanVault wipes all demo records and saves onboarded user settings', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      // Initially, database has default seed data
      final initialMeds = await deps.dbService.getMedicines();
      expect(initialMeds, isNotEmpty);

      final initialWater = await deps.dbService.getAllWaterLogs();
      expect(initialWater, isNotEmpty);

      // Perform clean vault initialization
      const customSettings = UserSettings(
        bodyWeightKg: 75.0,
        calorieTarget: 2400,
        activityLevel: 'intense',
      );
      await deps.dbService.initializeCleanVault(customSettings);

      // Verify medicines, water logs, and dose logs are wiped clean
      final medsAfter = await deps.dbService.getMedicines();
      expect(medsAfter, isEmpty);

      final waterAfter = await deps.dbService.getAllWaterLogs();
      expect(waterAfter, isEmpty);

      final dosesAfter = await deps.dbService.getDoseLogs();
      expect(dosesAfter, isEmpty);

      // Verify settings are saved with hasCompletedOnboarding: true
      final savedSettings = await deps.dbService.getUserSettings();
      expect(savedSettings.hasCompletedOnboarding, isTrue);
      expect(savedSettings.bodyWeightKg, equals(75.0));
      expect(savedSettings.calorieTarget, equals(2400));
      expect(savedSettings.activityLevel, equals('intense'));
    });

    test('seedDemoRegimen resets and populates demo medicines and water logs', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      // First wipe everything with a clean vault
      await deps.dbService.initializeCleanVault(const UserSettings());
      expect(await deps.dbService.getMedicines(), isEmpty);

      // Now call seedDemoRegimen
      await deps.dbService.seedDemoRegimen();

      final meds = await deps.dbService.getMedicines();
      expect(meds.length, equals(4));
      expect(meds.any((m) => m.name == 'metformin'), isTrue);
      expect(meds.any((m) => m.name == 'omega 3'), isTrue);

      final waterLogs = await deps.dbService.getAllWaterLogs();
      expect(waterLogs, isNotEmpty);
    });

    test('seedDemoRegimen with settings saves settings with hasCompletedOnboarding: true', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      await deps.dbService.initializeCleanVault(const UserSettings());
      const custom = UserSettings(bodyWeightKg: 85.0, themeMode: 'light');

      await deps.dbService.seedDemoRegimen(custom);

      final saved = await deps.dbService.getUserSettings();
      expect(saved.hasCompletedOnboarding, isTrue);
      expect(saved.bodyWeightKg, equals(85.0));
      expect(saved.themeMode, equals('light'));

      final meds = await deps.dbService.getMedicines();
      expect(meds.length, equals(4));
    });
  });

  group('SettingsRepository completeOnboarding Tests', () {
    test('completeOnboarding clean slate with firstMedicine seeds only that medicine', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final settingsRepo = deps.settingsRepo;
      final medicineRepo = deps.medicineRepo;

      final firstMed = Medicine(
        id: 'user_first_med',
        name: 'lisinopril',
        dosage: '10',
        unit: 'mg',
        scheduledTime: '09:00',
        createdAt: DateTime.now(),
      );

      const userSettings = UserSettings(
        bodyWeightKg: 82.0,
        calorieTarget: 2200,
        wakeTime: '06:30',
      );

      await settingsRepo.completeOnboarding(
        userSettings,
        isCleanSlate: true,
        firstMedicine: firstMed,
      );

      // Verify settings saved with hasCompletedOnboarding: true
      final retrievedSettings = await settingsRepo.getSettings();
      expect(retrievedSettings.hasCompletedOnboarding, isTrue);
      expect(retrievedSettings.bodyWeightKg, equals(82.0));
      expect(retrievedSettings.wakeTime, equals('06:30'));

      // Verify medicines contains exactly the user's first medicine
      final medicines = await medicineRepo.getMedicines();
      expect(medicines.length, equals(1));
      expect(medicines.first.id, equals('user_first_med'));
      expect(medicines.first.name, equals('lisinopril'));

      // Verify water logs are clean
      final waterLogs = await deps.dbService.getAllWaterLogs();
      expect(waterLogs, isEmpty);
    });

    test('completeOnboarding clean slate without firstMedicine leaves medicine locker empty', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final settingsRepo = deps.settingsRepo;
      final medicineRepo = deps.medicineRepo;

      await settingsRepo.completeOnboarding(
        const UserSettings(),
        isCleanSlate: true,
      );

      final retrievedSettings = await settingsRepo.getSettings();
      expect(retrievedSettings.hasCompletedOnboarding, isTrue);

      final medicines = await medicineRepo.getMedicines();
      expect(medicines, isEmpty);
    });

    test('completeOnboarding explore demo data seeds demo regimen and sets hasCompletedOnboarding true', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final settingsRepo = deps.settingsRepo;
      final medicineRepo = deps.medicineRepo;

      // Wipe first to verify fresh population
      await deps.dbService.initializeCleanVault(const UserSettings());
      expect(await medicineRepo.getMedicines(), isEmpty);

      // Complete onboarding with demo data
      await settingsRepo.completeOnboarding(
        const UserSettings(themeMode: 'light'),
        isCleanSlate: false,
      );

      final retrievedSettings = await settingsRepo.getSettings();
      expect(retrievedSettings.hasCompletedOnboarding, isTrue);
      expect(retrievedSettings.themeMode, equals('light'));

      final medicines = await medicineRepo.getMedicines();
      expect(medicines.length, equals(4));

      final waterLogs = await deps.dbService.getAllWaterLogs();
      expect(waterLogs, isNotEmpty);
    });

    test('initializeCleanVault wipes records and sets hasCompletedOnboarding to true', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final settingsRepo = deps.settingsRepo;
      final medicineRepo = deps.medicineRepo;

      await settingsRepo.initializeCleanVault(const UserSettings(bodyWeightKg: 70.0));

      final settings = await settingsRepo.getSettings();
      expect(settings.hasCompletedOnboarding, isTrue);
      expect(settings.bodyWeightKg, equals(70.0));

      final meds = await medicineRepo.getMedicines();
      expect(meds, isEmpty);
    });

    test('seedDemoRegimen seeds demo data and sets hasCompletedOnboarding to true', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final settingsRepo = deps.settingsRepo;
      final medicineRepo = deps.medicineRepo;

      // Clear first
      await settingsRepo.initializeCleanVault(const UserSettings());
      expect(await medicineRepo.getMedicines(), isEmpty);

      await settingsRepo.seedDemoRegimen(const UserSettings(themeMode: 'light'));

      final settings = await settingsRepo.getSettings();
      expect(settings.hasCompletedOnboarding, isTrue);
      expect(settings.themeMode, equals('light'));

      final meds = await medicineRepo.getMedicines();
      expect(meds.length, equals(4));
    });
  });
}
