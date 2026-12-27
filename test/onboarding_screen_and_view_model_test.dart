import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'helpers/test_dependencies.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('OnboardingViewModel Unit Tests', () {
    test('initial state defaults to Step 0, clean slate true, and no staged medicine', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(vm.dispose);
      expect(vm.currentStep, equals(0));
      expect(vm.isFirstStep, isTrue);
      expect(vm.isLastStep, isFalse);
      expect(vm.isCleanSlate, isTrue);
      expect(vm.firstMedicine, isNull);
      expect(vm.isLoading, isFalse);
      expect(vm.settings.bodyWeightKg, equals(68.0));
      expect(vm.settings.calorieTarget, equals(2100));
      expect(vm.settings.activityLevel, equals('moderate'));
    });

    test('step navigation respects 0 to 3 boundaries', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(vm.dispose);

      // Cannot go below 0
      vm.prevStep();
      expect(vm.currentStep, equals(0));

      // Advance through all 4 steps
      vm.nextStep();
      expect(vm.currentStep, equals(1));
      vm.nextStep();
      expect(vm.currentStep, equals(2));
      vm.nextStep();
      expect(vm.currentStep, equals(3));
      expect(vm.isLastStep, isTrue);

      // Cannot exceed 3
      vm.nextStep();
      expect(vm.currentStep, equals(3));

      // Step back
      vm.prevStep();
      expect(vm.currentStep, equals(2));

      // Direct jump with clamping
      vm.goToStep(1);
      expect(vm.currentStep, equals(1));
      vm.goToStep(99);
      expect(vm.currentStep, equals(3));
      vm.goToStep(-10);
      expect(vm.currentStep, equals(0));
    });

    test('hydration baseline updates modify working settings and calculate targets', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(vm.dispose);

      vm.updateWeight(80.0);
      expect(vm.settings.bodyWeightKg, equals(80.0));

      vm.updateActivity('intense');
      expect(vm.settings.activityLevel, equals('intense'));

      vm.updateCalorie(2500);
      expect(vm.settings.calorieTarget, equals(2500));

      // Computed target: 80 * 35 = 2800; (2500/100)*15 = 375; intense = 450; total = 3625 -> rounded to 50 = 3650
      expect(vm.settings.computedDailyTargetMl, equals(3650));
      expect(vm.settings.effectiveDailyTargetMl, equals(3650));

      // Custom override
      vm.updateCustomTarget(4000);
      expect(vm.settings.customTargetWaterMl, equals(4000));
      expect(vm.settings.effectiveDailyTargetMl, equals(4000));

      // Clear custom override
      vm.updateCustomTarget(null);
      expect(vm.settings.customTargetWaterMl, isNull);
      expect(vm.settings.effectiveDailyTargetMl, equals(3650));
    });

    test('routine and meal rhythm updates properly modify meal times and digestion pause buffers', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(vm.dispose);

      vm.updateMealPause(pre: 15, post: 60);
      expect(vm.settings.pauseBeforeMealMinutes, equals(15));
      expect(vm.settings.pauseAfterMealMinutes, equals(60));

      vm.updateRoutineTimes(
        wake: '06:00',
        sleep: '22:30',
        breakfast: '07:15',
        lunch: '12:45',
        dinner: '19:45',
      );
      expect(vm.settings.wakeTime, equals('06:00'));
      expect(vm.settings.sleepTime, equals('22:30'));
      expect(vm.settings.breakfastTime, equals('07:15'));
      expect(vm.settings.lunchTime, equals('12:45'));
      expect(vm.settings.dinnerTime, equals('19:45'));
    });

    test('system readiness updates and mode selection', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final unavailableVm = OnboardingViewModel(
        dependencies: deps,
        biometricService: BiometricService(
          auth: FakeTestLocalAuthentication(
            deviceSupported: false,
            checkBiometrics: false,
          ),
        ),
      );
      addTearDown(unavailableVm.dispose);
      expect(await unavailableVm.updateBiometricLock(true), isFalse);
      expect(unavailableVm.settings.biometricLockEnabled, isFalse);
      expect(unavailableVm.biometricLockError, isNotNull);

      final vm = OnboardingViewModel(
        dependencies: deps,
        biometricService: BiometricService(
          auth: FakeTestLocalAuthentication(authResult: true),
        ),
      );
      addTearDown(vm.dispose);

      expect(await vm.updateBiometricLock(true), isTrue);
      expect(vm.settings.biometricLockEnabled, isTrue);
      expect(vm.biometricLockError, isNull);

      expect(await vm.updateBiometricLock(false), isTrue);
      expect(vm.settings.biometricLockEnabled, isFalse);

      vm.setCleanSlate(false);
      expect(vm.isCleanSlate, isFalse);

      vm.setCleanSlate(true);
      expect(vm.isCleanSlate, isTrue);
    });

    test('medicine staging stores and clears firstMedicine', () {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(vm.dispose);
      expect(vm.firstMedicine, isNull);

      final med = Medicine(
        id: 'test_starter',
        name: 'atorvastatin',
        dosage: '20',
        unit: 'mg',
        scheduledTime: '21:00',
        createdAt: DateTime.now(),
      );

      vm.setFirstMedicine(med);
      expect(vm.firstMedicine, isNotNull);
      expect(vm.firstMedicine!.name, equals('atorvastatin'));

      vm.setFirstMedicine(null);
      expect(vm.firstMedicine, isNull);
    });

    test('completeOnboarding executes cleanly and invokes onComplete', () async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));
      await deps.dbService.database;
      final settingsRepo = deps.settingsRepo;
      final medRepo = deps.medicineRepo;

      final vm = OnboardingViewModel(
        dependencies: deps,
        settingsRepo: settingsRepo,
        medicineRepo: medRepo,
        initialSettings: const UserSettings(bodyWeightKg: 70.0),
      );
      addTearDown(vm.dispose);

      bool completedCalled = false;
      await vm.completeOnboarding(
        onComplete: () {
          completedCalled = true;
        },
      );

      expect(completedCalled, isTrue);
      final saved = await settingsRepo.getSettings();
      expect(saved.hasCompletedOnboarding, isTrue);
      expect(saved.bodyWeightKg, equals(70.0));
    });
  });

  group('OnboardingScreen Widget Tests (v2 4-step guided setup)', () {
    testWidgets('walks through welcome, routine & water, medicines, and cups & reminders', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm, dependencies: deps),
        ),
      );
      await tester.pump();

      // Step 0: Welcome
      expect(find.text('jal aushadhi'), findsOneWidget);
      expect(find.text('medicines and water timed around meals'), findsOneWidget);
      expect(find.text('stored on this phone'), findsOneWidget);
      expect(find.text('set up'), findsOneWidget);
      expect(find.text('restore backup'), findsOneWidget);

      await tester.tap(find.text('set up'));
      await tester.pumpAndSettle();

      // Step 1: Routine & water goal
      expect(find.text('your day & water'), findsOneWidget);
      expect(find.text('breakfast'), findsOneWidget);
      expect(find.text('lunch'), findsOneWidget);
      expect(find.text('dinner'), findsOneWidget);
      await tester.tap(find.text('3,000 ml'));
      await tester.pump();
      expect(vm.settings.effectiveDailyTargetMl, equals(3000));
      expect(vm.settings.customTargetWaterMl, equals(3000));

      // Expand calculator and change activity -> clears custom override and uses formula.
      await tester.ensureVisible(find.text('calculate by weight & activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('calculate by weight & activity'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('intense'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('intense'));
      await tester.pump();
      expect(vm.settings.customTargetWaterMl, isNull);
      expect(vm.settings.activityLevel, equals('intense'));
      expect(vm.settings.effectiveDailyTargetMl, equals(vm.settings.computedDailyTargetMl));

      await tester.tap(find.text('next'));
      await tester.pumpAndSettle();

      // Step 2: Add medicines
      expect(find.text('add your medicines'), findsOneWidget);
      expect(find.text('add medicine'), findsOneWidget);
      vm.addStagedMedicine(
        Medicine(
          id: 'onb-med-1',
          name: 'vitamin d3',
          dosage: '1000',
          unit: 'iu',
          scheduledTime: '08:30',
          foodTiming: 'after breakfast',
          createdAt: DateTime(2026, 12, 27),
        ),
      );
      await tester.pump();
      expect(find.text('vitamin d3'), findsOneWidget);
      expect(find.text('add another medicine'), findsOneWidget);

      await tester.tap(find.text('next'));
      await tester.pumpAndSettle();

      // Step 3: Cups & reminders
      expect(find.text('cups & reminders'), findsOneWidget);
      expect(find.text('mug'), findsOneWidget);
      expect(find.text('glass'), findsOneWidget);
      expect(find.text('bottle'), findsOneWidget);
      expect(find.text('notifications'), findsOneWidget);
      expect(find.text('start tracking'), findsOneWidget);
    });

    testWidgets('start tracking saves clean vault with staged meds and optional first glass', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });
      await tester.runAsync(() => deps.dbService.database);

      vm.addStagedMedicine(
        Medicine(
          id: 'stage-1',
          name: 'zinc',
          dosage: '15',
          unit: 'mg',
          scheduledTime: '20:30',
          foodTiming: 'after dinner',
          createdAt: DateTime(2026, 12, 27),
        ),
      );
      vm.setLogFirstGlass(true);
      vm.goToStep(OnboardingViewModel.lastStep);

      bool completed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(
            viewModel: vm,
            dependencies: deps,
            onComplete: () => completed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('start tracking'));
      await tester.pump();
      for (int i = 0; i < 60; i++) {
        if (completed) break;
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
      }
      expect(completed, isTrue);
      expect(vm.isCleanSlate, isTrue);

      final meds = await tester.runAsync(() => deps.medicineRepo.getMedicines());
      expect(meds!.map((m) => m.name), equals(['zinc']));
      final waterLogs = await tester.runAsync(() => deps.waterRepo.getTodayLogs());
      expect(waterLogs!.length, equals(1));
      expect(waterLogs.first.amountMl, equals(vm.settings.waterContainerMediumMl));
    });

    testWidgets('Replay mode preserves initialSettings and never offers restore overwrite', (WidgetTester tester) async {
      const existingSettings = UserSettings(
        bodyWeightKg: 84.0,
        calorieTarget: 2600,
        activityLevel: 'intense',
        customTargetWaterMl: 3500,
        biometricLockEnabled: true,
        hasCompletedOnboarding: true,
      );
      final deps = createScopedTestDependencies();
      final vm = OnboardingViewModel(
        dependencies: deps,
        initialSettings: existingSettings,
      );
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(
            viewModel: vm,
            dependencies: deps,
            isReplay: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('restore backup'), findsNothing);
      expect(
        find.text('add more medicines to your list'),
        findsOneWidget,
      );
      vm.goToStep(OnboardingViewModel.lastStep);
      await tester.pump();
      expect(find.text('save setup'), findsOneWidget);
      expect(vm.settings.biometricLockEnabled, isTrue);
      expect(vm.settings.activityLevel, equals('intense'));
    });
  });
}
