import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/repositories/settings_repository.dart';
import 'package:jal_aushadhi/data/repositories/water_repository.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  group('UserSettings Model - Pre/Post Meal Pause & Custom Target Override', () {
    test('Default values and effectiveDailyTargetMl fallback', () {
      const settings = UserSettings();
      expect(settings.pauseBeforeMealMinutes, equals(30));
      expect(settings.pauseAfterMealMinutes, equals(45));
      expect(settings.customTargetWaterMl, isNull);
      expect(settings.effectiveDailyTargetMl, equals(settings.computedDailyTargetMl));
    });

    test('effectiveDailyTargetMl returns custom target override when set', () {
      const settings = UserSettings(customTargetWaterMl: 3200);
      expect(settings.customTargetWaterMl, equals(3200));
      expect(settings.effectiveDailyTargetMl, equals(3200));
    });

    test('copyWith updates pause durations and custom target, and supports clearCustomTarget', () {
      const settings = UserSettings();
      final updated = settings.copyWith(
        pauseBeforeMealMinutes: 15,
        pauseAfterMealMinutes: 60,
        customTargetWaterMl: 2800,
      );

      expect(updated.pauseBeforeMealMinutes, equals(15));
      expect(updated.pauseAfterMealMinutes, equals(60));
      expect(updated.customTargetWaterMl, equals(2800));
      expect(updated.effectiveDailyTargetMl, equals(2800));

      // Reset override
      final reset = updated.copyWith(clearCustomTarget: true);
      expect(reset.customTargetWaterMl, isNull);
      expect(reset.effectiveDailyTargetMl, equals(reset.computedDailyTargetMl));
      final resetMap = reset.toMap();
      expect(resetMap.containsKey('customTargetWaterMl'), isTrue);
      expect(resetMap['customTargetWaterMl'], isNull);
    });

    test('toMap and fromMap serialize and deserialize pauseBeforeMealMinutes and customTargetWaterMl', () {
      const original = UserSettings(
        pauseBeforeMealMinutes: 45,
        pauseAfterMealMinutes: 30,
        customTargetWaterMl: 3500,
      );

      final map = original.toMap();
      expect(map['pauseBeforeMealMinutes'], equals(45));
      expect(map['pauseAfterMealMinutes'], equals(30));
      expect(map['customTargetWaterMl'], equals(3500));

      final restored = UserSettings.fromMap(map);
      expect(restored.pauseBeforeMealMinutes, equals(45));
      expect(restored.pauseAfterMealMinutes, equals(30));
      expect(restored.customTargetWaterMl, equals(3500));
      expect(restored.effectiveDailyTargetMl, equals(3500));

      // Safe fallback when columns are absent in map
      final legacyMap = <String, dynamic>{
        'bodyWeightKg': 70.0,
        'calorieTarget': 2000,
        'activityLevel': 'moderate',
      };
      final fromLegacy = UserSettings.fromMap(legacyMap);
      expect(fromLegacy.pauseBeforeMealMinutes, equals(30));
      expect(fromLegacy.pauseAfterMealMinutes, equals(45));
      expect(fromLegacy.customTargetWaterMl, isNull);
    });
  });

  group('LocalDbService - Database Schema & Persistence', () {
    test('Persists and retrieves configurable pre/post meal pause and custom target', () async {
      final dbService = LocalDbService.instance;
      const customSettings = UserSettings(
        pauseBeforeMealMinutes: 15,
        pauseAfterMealMinutes: 60,
        customTargetWaterMl: 3100,
      );

      await dbService.saveUserSettings(customSettings);
      final retrieved = await dbService.getUserSettings();

      expect(retrieved.pauseBeforeMealMinutes, equals(15));
      expect(retrieved.pauseAfterMealMinutes, equals(60));
      expect(retrieved.customTargetWaterMl, equals(3100));
      expect(retrieved.effectiveDailyTargetMl, equals(3100));
    });
  });

  group('WaterViewModel - Cadence Schedule & Meal Pause Logic', () {
    test('dynamicCadenceSlots respects both pauseBeforeMealMinutes and pauseAfterMealMinutes', () async {
      final waterRepo = WaterRepository();
      final settingsRepo = SettingsRepository();
      final vm = WaterViewModel(waterRepo: waterRepo, settingsRepo: settingsRepo);

      await settingsRepo.saveSettings(const UserSettings(
        wakeTime: '07:00',
        breakfastTime: '08:30',
        lunchTime: '13:00',
        dinnerTime: '20:00',
        sleepTime: '23:00',
        pauseBeforeMealMinutes: 45,
        pauseAfterMealMinutes: 60,
        customTargetWaterMl: 3400,
      ));

      await vm.loadWaterData();

      // Check dailyTargetMl uses custom override
      expect(vm.dailyTargetMl, equals(3400));

      final slots = vm.dynamicCadenceSlots;
      final preBfast = slots.firstWhere((s) => s.label == 'pre-breakfast');
      // 08:30 minus 45 minutes = 07:45
      expect(preBfast.scheduledTime, equals('07:45'));

      // Verify digestion pause slots exist
      final bufferSlots = slots.where((s) => s.isBuffer).toList();
      expect(bufferSlots.length, greaterThanOrEqualTo(3));
      for (final buffer in bufferSlots) {
        expect(buffer.bufferLabel, contains('pause'));
      }
    });

    test('isMealPause helper identifies pre-meal and post-meal windows correctly', () async {
      final vm = WaterViewModel(settingsRepo: SettingsRepository());
      final now = DateTime.now();

      // Breakfast at 08:00, pre-meal pause 30m, post-meal pause 45m
      // Window is 07:30 to 08:45
      final beforeWindow = DateTime(now.year, now.month, now.day, 7, 15);
      final inPreMealWindow = DateTime(now.year, now.month, now.day, 7, 45);
      final atMeal = DateTime(now.year, now.month, now.day, 8, 0);
      final inPostMealWindow = DateTime(now.year, now.month, now.day, 8, 30);
      final afterWindow = DateTime(now.year, now.month, now.day, 9, 0);

      expect(vm.isMealPause(beforeWindow), isFalse);
      expect(vm.isMealPause(inPreMealWindow), isTrue);
      expect(vm.isMealPause(atMeal), isTrue);
      expect(vm.isMealPause(inPostMealWindow), isTrue);
      expect(vm.isMealPause(afterWindow), isFalse);
    });
  });

  group('UI Verification - SettingsScreen & WaterHubScreen', () {
    testWidgets('SettingsScreen displays clinical header without silent bypass badge', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final settingsVm = SettingsViewModel(settingsRepo: SettingsRepository());
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await settingsVm.loadSettings();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify clear clinical title is present
      expect(find.text('reminders & alarm audio'), findsOneWidget);

      // 2. Verify misleading old titles / redundant badges are REMOVED
      expect(find.text('alerts & alarms'), findsNothing);
      expect(find.text('silent bypass'), findsNothing);

      // 3. Verify descriptive subtitles are present
      expect(find.textContaining('sound on silent'), findsOneWidget);
      expect(find.text('physical haptics'), findsOneWidget);
      expect(find.text('full-screen critical alarms'), findsOneWidget);

      // 4. Verify configurable pre-meal and post-meal pause selectors
      expect(find.text('pre-meal pause'), findsOneWidget);
      expect(find.text('post-meal pause'), findsOneWidget);

      // 5. Verify target water intake control
      expect(find.text('target water intake'), findsOneWidget);
    });

    testWidgets('WaterHubScreen displays effective target, custom target badge, and pre/post buffer info', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final settingsRepo = SettingsRepository();
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await settingsRepo.saveSettings(const UserSettings(
          pauseBeforeMealMinutes: 30,
          pauseAfterMealMinutes: 45,
          customTargetWaterMl: 3300,
        ));
      });

      final waterVm = WaterViewModel(settingsRepo: settingsRepo);
      await tester.runAsync(() async {
        await waterVm.loadWaterData();
      });

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WaterHubScreen(viewModel: waterVm),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();

      // Verify custom target badge is rendered
      expect(find.text('custom target'), findsOneWidget);

      // Verify effective daily target is rendered in hero text
      expect(find.textContaining('3,300 ml'), findsOneWidget);

      // Verify digestion buffer row displays both pre-meal and post-meal durations
      expect(find.text('buffer: 30m pre-meal · 45m post-meal'), findsOneWidget);
    });

    test('SQLite persistence clears customTargetWaterMl back to null when reset', () async {
      await LocalDbService.instance.saveUserSettings(
        const UserSettings(customTargetWaterMl: 3400),
      );
      expect((await LocalDbService.instance.getUserSettings()).customTargetWaterMl, equals(3400));

      final current = await LocalDbService.instance.getUserSettings();
      await LocalDbService.instance.saveUserSettings(current.copyWith(clearCustomTarget: true));

      final cleared = await LocalDbService.instance.getUserSettings();
      expect(cleared.customTargetWaterMl, isNull);
    });
  });
}
