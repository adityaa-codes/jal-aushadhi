import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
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
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final dbService = deps.dbService;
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
      final deps = createScopedTestDependencies();
      final waterRepo = deps.waterRepo;
      final settingsRepo = deps.settingsRepo;
      final vm = WaterViewModel(dependencies: deps, waterRepo: waterRepo, settingsRepo: settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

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
      final deps = createScopedTestDependencies();
      final vm = WaterViewModel(dependencies: deps, settingsRepo: deps.settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });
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

      final deps = createScopedTestDependencies();
      final settingsVm = SettingsViewModel(dependencies: deps, settingsRepo: deps.settingsRepo);
      addTearDown(() async {
        settingsVm.dispose();
        await disposeScopedTestDependencies(deps);
      });
      await tester.runAsync(() async {
        await deps.dbService.database;
        await settingsVm.loadSettings();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm, dependencies: deps),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Verify lean v2 Settings hub rows without silent bypass clutter
      expect(find.text('reminders & sound'), findsOneWidget);
      expect(find.text('app lock'), findsOneWidget);
      expect(find.text('backups & data'), findsOneWidget);
      expect(find.text('partner sharing'), findsOneWidget);
      expect(find.text('silent bypass'), findsNothing);

      // 2. Open reminders & sound sub-page and confirm calm controls
      await tester.tap(find.text('reminders & sound'));
      await tester.pumpAndSettle();
      expect(find.text('reminder sound'), findsOneWidget);
      expect(find.text('vibration'), findsOneWidget);
      expect(find.text('reminders not ringing?'), findsOneWidget);
      expect(find.text('reschedule on reboot'), findsNothing);
    });

    testWidgets('WaterHubScreen displays effective target and opens unified goal & schedule controls', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final deps = createScopedTestDependencies();
      final settingsRepo = deps.settingsRepo;
      final waterVm = WaterViewModel(dependencies: deps, settingsRepo: settingsRepo);
      addTearDown(() async {
        waterVm.dispose();
        await disposeScopedTestDependencies(deps);
      });
      await tester.runAsync(() async {
        await deps.dbService.database;
        await settingsRepo.saveSettings(const UserSettings(
          pauseBeforeMealMinutes: 30,
          pauseAfterMealMinutes: 45,
          customTargetWaterMl: 3300,
        ));
        await waterVm.loadWaterData();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WaterHubScreen(viewModel: waterVm),
          ),
        ),
      );
      await tester.pump();

      // Verify effective daily target is rendered in hero text
      expect(find.textContaining('3,300 ml'), findsOneWidget);

      // Open unified goal & schedule page and verify split before/after meal pauses
      await tester.tap(find.byTooltip('goal and schedule'));
      await tester.pumpAndSettle();
      expect(find.text('goal & schedule'), findsOneWidget);
      expect(find.text('before meals'), findsOneWidget);
      expect(find.text('after meals'), findsOneWidget);
      expect(find.text('set your own daily goal'), findsOneWidget);
    });

    test('SQLite persistence clears customTargetWaterMl back to null when reset', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      await deps.dbService.saveUserSettings(
        const UserSettings(customTargetWaterMl: 3400),
      );
      expect((await deps.dbService.getUserSettings()).customTargetWaterMl, equals(3400));

      final current = await deps.dbService.getUserSettings();
      await deps.dbService.saveUserSettings(current.copyWith(clearCustomTarget: true));

      final cleared = await deps.dbService.getUserSettings();
      expect(cleared.customTargetWaterMl, isNull);
    });
  });
}
