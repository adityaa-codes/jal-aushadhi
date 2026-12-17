import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/repositories/medicine_repository.dart';
import 'package:jal_aushadhi/data/repositories/settings_repository.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';

import 'package:local_auth/local_auth.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';

class _FakeLocalAuth extends Fake implements LocalAuthentication {
  @override
  Future<bool> isDeviceSupported() async => true;

  @override
  Future<bool> get canCheckBiometrics async => true;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    BiometricService.instance = BiometricService(auth: _FakeLocalAuth());
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  group('OnboardingViewModel Unit Tests', () {
    test('initial state defaults to Step 0, clean slate true, and no staged medicine', () {
      final vm = OnboardingViewModel();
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

    test('step navigation respects 0 to 4 boundaries', () {
      final vm = OnboardingViewModel();

      // Cannot go below 0
      vm.prevStep();
      expect(vm.currentStep, equals(0));

      // Advance through all 5 steps
      vm.nextStep();
      expect(vm.currentStep, equals(1));
      vm.nextStep();
      expect(vm.currentStep, equals(2));
      vm.nextStep();
      expect(vm.currentStep, equals(3));
      vm.nextStep();
      expect(vm.currentStep, equals(4));
      expect(vm.isLastStep, isTrue);

      // Cannot exceed 4
      vm.nextStep();
      expect(vm.currentStep, equals(4));

      // Step back
      vm.prevStep();
      expect(vm.currentStep, equals(3));

      // Direct jump with clamping
      vm.goToStep(1);
      expect(vm.currentStep, equals(1));
      vm.goToStep(99);
      expect(vm.currentStep, equals(4));
      vm.goToStep(-10);
      expect(vm.currentStep, equals(0));
    });

    test('hydration baseline updates modify working settings and calculate targets', () {
      final vm = OnboardingViewModel();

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
      final vm = OnboardingViewModel();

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

    test('system readiness updates and mode selection', () {
      final vm = OnboardingViewModel();

      vm.updateBiometricLock(true);
      expect(vm.settings.biometricLockEnabled, isTrue);

      vm.setCleanSlate(false);
      expect(vm.isCleanSlate, isFalse);

      vm.setCleanSlate(true);
      expect(vm.isCleanSlate, isTrue);
    });

    test('medicine staging stores and clears firstMedicine', () {
      final vm = OnboardingViewModel();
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
      await LocalDbService.instance.database;
      final settingsRepo = SettingsRepository();
      final medRepo = MedicineRepository();

      final vm = OnboardingViewModel(
        settingsRepo: settingsRepo,
        medicineRepo: medRepo,
        initialSettings: const UserSettings(bodyWeightKg: 70.0),
      );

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

  group('OnboardingScreen Widget Tests', () {
    testWidgets('renders top progress segments and Step 0 Privacy Pledge', (WidgetTester tester) async {
      final vm = OnboardingViewModel();

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm),
        ),
      );
      await tester.pump();

      // Progress bar segments
      expect(find.text('01 privacy'), findsOneWidget);
      expect(find.text('02 hydration'), findsOneWidget);
      expect(find.text('03 routine'), findsOneWidget);
      expect(find.text('04 system'), findsOneWidget);
      expect(find.text('05 medicine'), findsOneWidget);
      expect(find.text('step 1 of 5'), findsOneWidget);

      // Step 0 content
      expect(find.text('jal aushadhi · clinical vault'), findsWidgets);
      expect(find.text('100% on-device sqlite storage'), findsOneWidget);
      expect(find.text('zero telemetry & analytics'), findsOneWidget);
      expect(find.text('dual health rhythm'), findsOneWidget);
      expect(find.text('next: hydration baseline →'), findsOneWidget);

      // Tap next button to advance to Step 1
      await tester.tap(find.text('next: hydration baseline →'));
      await tester.pumpAndSettle();

      expect(vm.currentStep, equals(1));
      expect(find.text('biometric hydration baseline'), findsOneWidget);
      expect(find.text('dynamic formula target'), findsOneWidget);
    });

    testWidgets('Step 1 allows weight and activity adjustments and custom target override',
        (WidgetTester tester) async {
      final vm = OnboardingViewModel(initialStep: 1);

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm),
        ),
      );
      await tester.pump();

      expect(find.text('biometric hydration baseline'), findsOneWidget);
      expect(find.text('68.0 kg'), findsOneWidget);

      // Increment weight
      await tester.tap(find.text('+').first);
      await tester.pump();
      expect(vm.settings.bodyWeightKg, equals(69.0));

      // Select intense activity chip
      await tester.tap(find.text('intense (+450ml)'));
      await tester.pump();
      expect(vm.settings.activityLevel, equals('intense'));

      // Toggle custom target override
      expect(find.text('custom target override'), findsOneWidget);
      final switchFinder = find.byType(Switch);
      expect(switchFinder, findsOneWidget);
      await tester.ensureVisible(switchFinder);
      await tester.tap(switchFinder);
      await tester.pump();

      expect(find.text('manual target:'), findsOneWidget);
    });

    testWidgets('Step 2 displays routine time pickers, meal pauses, and gastric enzyme rationale',
        (WidgetTester tester) async {
      final vm = OnboardingViewModel(initialStep: 2);

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm),
        ),
      );
      await tester.pump();

      expect(find.text('daily routine & meal rhythm'), findsOneWidget);
      expect(find.text('circadian sleep-wake cycle'), findsOneWidget);
      expect(find.text('wake-up'), findsOneWidget);
      expect(find.text('sleep time'), findsOneWidget);
      expect(find.text('breakfast'), findsOneWidget);
      expect(find.text('lunch'), findsOneWidget);
      expect(find.text('dinner'), findsOneWidget);

      // Digestion pause buffers
      expect(find.text('digestion pause buffers'), findsOneWidget);
      expect(find.text('pre-meal fluid pause:'), findsOneWidget);
      expect(find.text('post-meal fluid pause:'), findsOneWidget);
      expect(find.text('clinical rationale · gastric enzyme dilution'), findsOneWidget);

      // Select 15m pre-meal pause
      final pause15m = find.text('15m').first;
      await tester.ensureVisible(pause15m);
      await tester.tap(pause15m);
      await tester.pump();
      expect(vm.settings.pauseBeforeMealMinutes, equals(15));
    });

    testWidgets('Step 3 displays system permissions, exact alarm explanation, and vault mode',
        (WidgetTester tester) async {
      final vm = OnboardingViewModel(initialStep: 3);

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm),
        ),
      );
      await tester.pump();

      expect(find.text('system readiness & permissions'), findsOneWidget);
      expect(find.text('scheduled alarm notifications'), findsOneWidget);
      expect(find.text('exact alarms (android 14+)'), findsOneWidget);
      expect(find.text('biometric vault lock'), findsOneWidget);
      expect(find.text('vault initialization mode'), findsOneWidget);
      expect(find.text('clean vault (start fresh)'), findsOneWidget);
      expect(find.text('explore demo data'), findsOneWidget);

      // Tap Explore Demo Data
      await tester.ensureVisible(find.text('explore demo data'));
      await tester.tap(find.text('explore demo data'));
      await tester.pump();
      expect(vm.isCleanSlate, isFalse);

      // Tap Clean Vault
      await tester.ensureVisible(find.text('clean vault (start fresh)'));
      await tester.tap(find.text('clean vault (start fresh)'));
      await tester.pump();
      expect(vm.isCleanSlate, isTrue);
    });

    testWidgets('Step 4 showcases capabilities, starter presets, skip option, and vault entry',
        (WidgetTester tester) async {
      await LocalDbService.instance.database;
      final vm = OnboardingViewModel(initialStep: 4);

      bool completed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    ctx,
                    MaterialPageRoute<void>(
                      builder: (_) => OnboardingScreen(
                        viewModel: vm,
                        onComplete: () {
                          completed = true;
                        },
                      ),
                    ),
                  );
                },
                child: const Text('launch onboarding'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('launch onboarding'));
      await tester.pumpAndSettle();

      expect(find.text('guided first medicine & showcase'), findsOneWidget);
      expect(find.text('locker capabilities showcase'), findsOneWidget);
      expect(find.text('1. meal-correlated timing'), findsOneWidget);
      expect(find.text('2. critical alarm bypass'), findsOneWidget);
      expect(find.text('3. auto inventory & refill warnings'), findsOneWidget);

      // Starters
      expect(find.text('daily vitamin d3'), findsOneWidget);
      expect(find.text('metformin'), findsOneWidget);
      expect(find.text('thyroxine'), findsOneWidget);
      expect(find.text('+ custom medicine'), findsOneWidget);

      // Stage Vitamin D3
      await tester.ensureVisible(find.text('daily vitamin d3'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('daily vitamin d3'));
      await tester.pumpAndSettle();

      expect(vm.firstMedicine, isNotNull);
      expect(vm.firstMedicine!.name, equals('vitamin d3'));
      expect(find.text('staged: vitamin d3 (1000IU)'), findsOneWidget);

      // Tap skip to clear
      await tester.ensureVisible(find.text('skip for now (continue with clean empty locker)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('skip for now (continue with clean empty locker)'));
      await tester.pumpAndSettle();
      expect(vm.firstMedicine, isNull);

      // Finish onboarding
      final enterBtn = find.text('initialize vault & enter →');
      expect(enterBtn, findsOneWidget);
      await tester.ensureVisible(enterBtn);
      await tester.pumpAndSettle();

      // Execute tap and await asynchronous DB initialization
      await tester.tap(enterBtn);
      await tester.pump();
      await tester.runAsync(() async {
        for (int i = 0; i < 40; i++) {
          if (completed) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();

      expect(completed, isTrue);
    });

    testWidgets('Step segments allow jumping directly between steps', (WidgetTester tester) async {
      final vm = OnboardingViewModel();

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(viewModel: vm),
        ),
      );
      await tester.pump();

      expect(vm.currentStep, equals(0));

      // Jump directly to 04 system
      await tester.tap(find.text('04 system'));
      await tester.pumpAndSettle();
      expect(vm.currentStep, equals(3));
      expect(find.text('system readiness & permissions'), findsOneWidget);

      // Jump directly to 02 hydration
      await tester.tap(find.text('02 hydration'));
      await tester.pumpAndSettle();
      expect(vm.currentStep, equals(1));
      expect(find.text('biometric hydration baseline'), findsOneWidget);
    });

    testWidgets('Replay mode displays replay title and save changes label',
        (WidgetTester tester) async {
      final vm = OnboardingViewModel(initialStep: 4);

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(
            viewModel: vm,
            isReplay: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('clinical vault · replay'), findsOneWidget);
      expect(find.text('save changes & return →'), findsOneWidget);
    });

    testWidgets('Replay mode preserves initialSettings instead of overwriting with defaults',
        (WidgetTester tester) async {
      const existingSettings = UserSettings(
        bodyWeightKg: 84.0,
        calorieTarget: 2600,
        activityLevel: 'intense',
        biometricLockEnabled: true,
        hasCompletedOnboarding: true,
      );
      final vm = OnboardingViewModel(
        initialSettings: existingSettings,
        initialStep: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(
            viewModel: vm,
            isReplay: true,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('84.0 kg'), findsOneWidget);
      expect(vm.settings.biometricLockEnabled, isTrue);
      expect(vm.settings.activityLevel, equals('intense'));
    });
  });
}
