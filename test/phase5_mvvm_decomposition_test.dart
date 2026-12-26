import 'dart:async';
import 'dart:ui' show Tristate;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/services/backup_service.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/domain_bounds.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/widgets/medicine_locker_dialogs.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/restore_progress_modal.dart';
import 'package:jal_aushadhi/ui/features/settings/views/widgets/settings_appearance_metrics_section.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';

class _ControlledBackupService extends BackupService {
  Completer<BackupResult>? restoreCompleter;

  _ControlledBackupService({required super.dbService});

  @override
  Future<BackupResult> restoreVault(
    String input, {
    bool isOnlineMode = false,
    void Function(String step, double progress)? onProgress,
  }) {
    onProgress?.call('verifying backup snapshot...', 0.45);
    return restoreCompleter!.future;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 5 MVVM & Decomposition Verification', () {
    test('SettingsViewModel.updateSettings serializes rapid consecutive updates without clobbering', () async {
      final deps = AppDependencies.createDefault(
        dbPathOverride: inMemoryDatabasePath,
        notificationTestOverride: true,
        widgetTestOverride: true,
      );
      addTearDown(deps.dbService.closeDatabase);

      await deps.dbService.database;
      const base = UserSettings(bodyWeightKg: 65.0, calorieTarget: 2000);
      await deps.settingsRepo.saveSettings(base);

      final vm = SettingsViewModel(dependencies: deps);
      addTearDown(vm.dispose);
      await vm.loadSettings();

      final futures = [
        vm.updateSettings(base.copyWith(bodyWeightKg: 70.0, calorieTarget: 2100)),
        vm.updateSettings(base.copyWith(bodyWeightKg: 74.0, calorieTarget: 2200)),
        vm.updateSettings(base.copyWith(bodyWeightKg: 79.0, calorieTarget: 2350)),
        vm.updateSettings(base.copyWith(bodyWeightKg: 82.0, calorieTarget: 2500)),
      ];
      await Future.wait(futures);

      expect(vm.settings.bodyWeightKg, equals(82.0));
      expect(vm.settings.calorieTarget, equals(2500));

      final persisted = await deps.settingsRepo.getSettings();
      expect(persisted.bodyWeightKg, equals(82.0));
      expect(persisted.calorieTarget, equals(2500));
    });

    test('WaterViewModel invalidates dynamicCadenceSlots at 30m cutoff and clears pendingCustomLogTime', () async {
      final deps = AppDependencies.createDefault(
        dbPathOverride: inMemoryDatabasePath,
        notificationTestOverride: true,
        widgetTestOverride: true,
      );
      addTearDown(deps.dbService.closeDatabase);

      await deps.dbService.database;
      await deps.settingsRepo.saveSettings(
        const UserSettings(
          wakeTime: '07:00',
          breakfastTime: '08:00',
          lunchTime: '13:00',
          dinnerTime: '20:00',
          sleepTime: '23:00',
        ),
      );

      var currentNow = DateTime(2026, 6, 15, 7, 10);
      final vm = WaterViewModel(
        dependencies: deps,
        clock: () => currentNow,
      );
      addTearDown(vm.dispose);
      await vm.loadWaterData();

      final initialSlots = vm.dynamicCadenceSlots;
      expect(initialSlots.firstWhere((s) => s.label == 'wake-up').isMissed, isFalse);

      // Inside same day & before 07:30 cutoff -> cached list preserved.
      currentNow = DateTime(2026, 6, 15, 7, 25);
      expect(identical(vm.dynamicCadenceSlots, initialSlots), isTrue);

      // Cross 07:30 cutoff -> cache invalidates and marks wake-up missed.
      currentNow = DateTime(2026, 6, 15, 7, 35);
      final updatedSlots = vm.dynamicCadenceSlots;
      expect(identical(updatedSlots, initialSlots), isFalse);
      expect(updatedSlots.firstWhere((s) => s.label == 'wake-up').isMissed, isTrue);

      // Cross calendar midnight -> cache invalidates cleanly for new day.
      currentNow = DateTime(2026, 6, 16, 7, 10);
      final nextDaySlots = vm.dynamicCadenceSlots;
      expect(identical(nextDaySlots, updatedSlots), isFalse);
      expect(nextDaySlots.firstWhere((s) => s.label == 'wake-up').isMissed, isFalse);

      // Logging clears pending custom log timestamp.
      final customAt = DateTime(2026, 6, 16, 7, 5);
      vm.setPendingCustomLogTime(customAt);
      expect(vm.pendingCustomLogTime, equals(customAt));
      final logged = await vm.logWater(250, mealContext: 'wake-up');
      expect(logged, isNotNull);
      expect(logged!.timestamp, equals(customAt));
      expect(vm.pendingCustomLogTime, isNull);
    });

    test('OnboardingViewModel exposes circadian validation issues and validates lowercase custom medicine inputs', () {
      expect(
        OnboardingViewModel.customUnitOptions,
        equals(['mg', 'mcg', 'ml', 'iu', 'tabs']),
      );
      expect(
        OnboardingViewModel.preMealPauseOptions,
        equals([0, 15, 30, 45, 60]),
      );

      final deps = AppDependencies.createDefault(
        dbPathOverride: inMemoryDatabasePath,
        notificationTestOverride: true,
        widgetTestOverride: true,
      );
      addTearDown(deps.dbService.closeDatabase);

      final vm = OnboardingViewModel(
        dependencies: deps,
        initialSettings: const UserSettings(
          wakeTime: '09:00',
          breakfastTime: '08:00',
          lunchTime: '13:00',
          dinnerTime: '20:00',
          sleepTime: '23:00',
        ),
      );
      addTearDown(vm.dispose);

      expect(vm.circadianValidationIssues, isNotEmpty);

      vm.toggleCustomMedicineExpanded();
      vm.updateCustomMedicineFields(name: '', dosage: '-5');
      expect(vm.validateForCompletion(), isFalse);
      expect(vm.customNameError, equals('Medicine name is required'));
      expect(vm.customDosageError, equals('Enter positive number'));

      vm.updateCustomMedicineFields(
        name: 'Magnesium',
        dosage: '500',
        unit: 'tabs',
        stock: 10,
        refillThreshold: 25,
      );
      expect(vm.customRefillThreshold, equals(10));
      expect(vm.validateForCompletion(), isTrue);
      expect(vm.firstMedicine, isNotNull);
      expect(vm.firstMedicine!.unit, equals('tabs'));
      expect(vm.firstMedicine!.refillThreshold, equals(10));
    });

    testWidgets('MedicineFormModal preserves custom weekdays on edit, clamps threshold, and keeps onSave errors visible', (tester) async {
      final initial = Medicine(
        id: 'med-custom-days',
        name: 'Omega 3',
        dosage: '1000',
        unit: 'mg',
        scheduledTime: '09:00',
        frequency: 'mon, wed, fri',
        currentStock: 6,
        refillThreshold: 20,
        totalQuantity: 8,
        createdAt: DateTime(2026, 6, 1),
      );

      var failFirstSave = true;
      Medicine? savedMedicine;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    MedicineFormModal.show(
                      context,
                      initialMedicine: initial,
                      onSave: (med) async {
                        if (failFirstSave) {
                          throw StateError('disk full');
                        }
                        savedMedicine = med;
                      },
                    );
                  },
                  child: const Text('open form'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open form'));
      await tester.pumpAndSettle();

      // Expand '+ more options' to inspect preserved custom weekdays.
      await tester.tap(find.text('+ more options'));
      await tester.pumpAndSettle();
      expect(find.text('mon'), findsOneWidget);
      expect(find.text('fri'), findsOneWidget);

      final submitBtn = find.text('save changes');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Failure must keep modal open and display inline error.
      expect(find.byType(MedicineFormModal), findsOneWidget);
      expect(find.textContaining('could not save medicine:'), findsOneWidget);
      expect(savedMedicine, isNull);

      failFirstSave = false;
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byType(MedicineFormModal), findsNothing);
      expect(savedMedicine, isNotNull);
      expect(savedMedicine!.frequency, equals('mon, wed, fri'));
      expect(savedMedicine!.refillThreshold, equals(8));
    });

    testWidgets('stepRefillAmount and refill dialog step 1 -> 5 -> 10 cleanly', (tester) async {
      expect(stepRefillAmount(1, increment: true), equals(5));
      expect(stepRefillAmount(5, increment: true), equals(10));
      expect(stepRefillAmount(10, increment: false), equals(5));
      expect(stepRefillAmount(5, increment: false), equals(1));

      final med = Medicine(
        id: 'med-refill',
        name: 'Zinc',
        dosage: '50',
        unit: 'mg',
        scheduledTime: '12:00',
        currentStock: 2,
        totalQuantity: 30,
        createdAt: DateTime(2026, 6, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    showMedicineRefillDialog(context, medicine: med);
                  },
                  child: const Text('refill dialog'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('refill dialog'));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('+30')), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Increase refill amount'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('+35')), findsOneWidget);
    });

    testWidgets('SettingsFormulaSection enforces weight/calorie bounds and displays activity bonus formula', (tester) async {
      final semanticsHandle = tester.ensureSemantics();

      late final AppDependencies deps;
      late final SettingsViewModel vm;
      const minSettings = UserSettings(
        bodyWeightKg: DomainBounds.minBodyWeightKg,
        calorieTarget: DomainBounds.minCalorieTarget,
        activityLevel: 'intense',
      );
      await tester.runAsync(() async {
        deps = AppDependencies.createDefault(
          dbPathOverride: inMemoryDatabasePath,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        await deps.dbService.database;
        await deps.settingsRepo.saveSettings(minSettings);
        vm = SettingsViewModel(dependencies: deps);
        await vm.loadSettings();
      });
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: vm,
                builder: (_, _) => SettingsFormulaSection(viewModel: vm),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('+ 450ml activity'), findsOneWidget);
      expect(find.text('${minSettings.computedDailyTargetMl} ml/day'), findsOneWidget);

      final decWeightNode = tester.getSemantics(find.bySemanticsLabel('Decrease body weight'));
      final decCaloriesNode = tester.getSemantics(find.bySemanticsLabel('Decrease daily calories'));
      expect(decWeightNode.flagsCollection.isEnabled, Tristate.isFalse);
      expect(decCaloriesNode.flagsCollection.isEnabled, Tristate.isFalse);

      await tester.runAsync(
        () => vm.updateSettings(
          const UserSettings(
            bodyWeightKg: DomainBounds.maxBodyWeightKg,
            calorieTarget: DomainBounds.maxCalorieTarget,
            activityLevel: 'sedentary',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.textContaining('+ 0ml activity'), findsOneWidget);
      final incWeightNode = tester.getSemantics(find.bySemanticsLabel('Increase body weight'));
      final incCaloriesNode = tester.getSemantics(find.bySemanticsLabel('Increase daily calories'));
      expect(incWeightNode.flagsCollection.isEnabled, Tristate.isFalse);
      expect(incCaloriesNode.flagsCollection.isEnabled, Tristate.isFalse);

      semanticsHandle.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(deps.dbService.closeDatabase);
    });

    testWidgets('RestoreProgressModal locks PopScope while running and shows close button if reload throws', (tester) async {
      late final LocalDbService db;
      late final _ControlledBackupService controlledBackup;
      late final AppDependencies deps;
      await tester.runAsync(() async {
        db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        await db.database;
        controlledBackup = _ControlledBackupService(dbService: db);
        controlledBackup.restoreCompleter = Completer<BackupResult>();
        deps = AppDependencies.createDefault(
          dbService: db,
          backupService: controlledBackup,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
      });
      final vm = SettingsViewModel(dependencies: deps);
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RestoreProgressModal(
              viewModel: vm,
              payload: '{}',
              onVaultRestored: () {
                throw StateError('reload boom');
              },
            ),
          ),
        ),
      );
      await tester.pump();

      final pendingPop = tester.widget<PopScope>(find.byType(PopScope));
      expect(pendingPop.canPop, isFalse);

      controlledBackup.restoreCompleter!.complete(
        const BackupResult(success: true, message: 'ok'),
      );
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
        if (find.text('close').evaluate().isNotEmpty) break;
      }

      final finishedPop = tester.widget<PopScope>(find.byType(PopScope));
      expect(finishedPop.canPop, isTrue);
      expect(find.text('restore failed'), findsWidgets);
      expect(find.textContaining('reload boom'), findsOneWidget);
      expect(find.text('close'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(db.closeDatabase);
    });
  });
}
