import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'helpers/test_dependencies.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/activity_log_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/activity_log_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/view_models/medicine_view_model.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 4 UI & Flow Tests', () {
    testWidgets('MedicineFormModal validates numeric dosage and updates existing prescription',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final medRepo = deps.medicineRepo;
      final vm = MedicineViewModel(dependencies: deps, medRepo: medRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });
      final existingMed = Medicine(
        id: 'med-edit-1',
        name: 'atorvastatin',
        dosage: '10',
        unit: 'mg',
        format: 'pill',
        scheduledTime: '21:00',
        foodTiming: 'after food',
        frequency: 'daily',
        currentStock: 4,
        totalQuantity: 30,
        refillThreshold: 7,
        instructions: 'take before bedtime',
        createdAt: DateTime(2026, 1, 10),
      );
      final secondLowStock = Medicine(
        id: 'med-low-2',
        name: 'zinc drops',
        dosage: '5',
        unit: 'ml',
        format: 'drops',
        scheduledTime: '09:00',
        foodTiming: 'with meal',
        frequency: 'daily',
        currentStock: 2,
        totalQuantity: 20,
        refillThreshold: 5,
        createdAt: DateTime(2026, 1, 10),
      );

      await tester.runAsync(() async {
        await deps.dbService.database;
        await deps.dbService.clearAllData();
        await medRepo.addMedicine(existingMed);
        await medRepo.addMedicine(secondLowStock);
        await vm.loadMedicines();
      });

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(body: MedicineLockerScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();

      // Both low-stock medicines should render refill banners (not only lowStock.first).
      expect(find.text('atorvastatin · 4 left'), findsOneWidget);
      expect(find.text('zinc drops · 2 left'), findsOneWidget);

      // Open detail view on atorvastatin, then open Edit modal.
      await tester.tap(find.text('atorvastatin'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('edit atorvastatin'));
      await tester.pumpAndSettle();

      expect(find.text('edit medicine'), findsOneWidget);
      expect(find.text('save changes'), findsOneWidget);

      // Switch format to syrup, then expand 'more options' to edit optional dose and unit.
      await tester.tap(find.text('syrup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('more options'));
      await tester.pumpAndSettle();

      // Invalid dosage prevents submission cleanly.
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(1), '0');
      await tester.ensureVisible(find.text('save changes'));
      await tester.tap(find.text('save changes'));
      await tester.pumpAndSettle();
      expect(find.text('enter a valid number'), findsOneWidget);
      expect(find.text('edit medicine'), findsOneWidget);

      // Fix dosage and name, then submit.
      await tester.enterText(textFields.at(0), 'atorvastatin forte');
      await tester.enterText(textFields.at(1), '20');
      await tester.ensureVisible(find.text('save changes'));
      await tester.tap(find.text('save changes'));
      await tester.pump();
      for (int i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (find.byType(MedicineFormModal).evaluate().isEmpty) {
          break;
        }
      }
      await tester.pump(const Duration(milliseconds: 300));

      final updatedList = await tester.runAsync(() => medRepo.getMedicines());
      final edited = updatedList!.firstWhere((m) => m.id == 'med-edit-1');
      expect(edited.name, equals('atorvastatin forte'));
      expect(edited.dosage, equals('20'));
      expect(edited.format, equals('syrup'));
      expect(edited.createdAt, equals(DateTime(2026, 1, 10)));

      // Manual refill dialog from detail screen adds custom preset (+60).
      await tester.tap(find.text('custom'));
      await tester.pumpAndSettle();
      expect(find.text('refill atorvastatin forte'), findsOneWidget);
      await tester.tap(find.text('+60'));
      await tester.pump();
      await tester.tap(find.text('confirm refill'));
      await tester.pump();
      for (int i = 0; i < 40; i++) {
        if (find.text('added +60').evaluate().isNotEmpty) {
          break;
        }
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      await tester.pumpAndSettle();

      final refilledList = await tester.runAsync(() => medRepo.getMedicines());
      final refilled = refilledList!.firstWhere((m) => m.id == 'med-edit-1');
      expect(refilled.currentStock, equals(64));

      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Settings restore dialog disposes controller safely across cancel and reopen',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final vm = SettingsViewModel(dependencies: deps, settingsRepo: deps.settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });
      await tester.runAsync(() async {
        await deps.dbService.database;
        await vm.loadSettings();
      });

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(body: SettingsScreen(viewModel: vm)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('backups & data'));
      await tester.pumpAndSettle();
      final restoreBtn = find.text('restore backup');

      // Open, type, cancel, and reopen to verify no disposed-controller crash.
      await tester.tap(restoreBtn);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '{"broken": true}');
      await tester.tap(find.text('cancel'));
      await tester.pumpAndSettle();

      await tester.tap(restoreBtn);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      await tester.tap(find.text('cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('Settings theme toggle persists light/dark choice to SQLite settings',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      deps.themeController.setMode(ThemeMode.dark);
      final settingsRepo = deps.settingsRepo;
      final vm = SettingsViewModel(dependencies: deps, settingsRepo: settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await vm.loadSettings();
      });

      await tester.pumpWidget(
        ListenableBuilder(
          listenable: deps.themeController,
          builder: (context, _) => MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: deps.themeController.themeMode,
            home: SettingsScreen(viewModel: vm, dependencies: deps),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('light'), findsOneWidget);
      await tester.tap(find.text('light'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();

      final savedAfterLight = await tester.runAsync(() => settingsRepo.getSettings());
      expect(savedAfterLight!.themeMode, equals('light'));
      expect(deps.themeController.themeMode, equals(ThemeMode.light));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('WaterHubScreen guards 0ml slots when goal met and shows goal met label',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final waterRepo = deps.waterRepo;
      final settingsRepo = deps.settingsRepo;
      final vm = WaterViewModel(dependencies: deps, waterRepo: waterRepo, settingsRepo: settingsRepo);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await deps.dbService.initializeCleanVault(
          const UserSettings(customTargetWaterMl: 500, hasCompletedOnboarding: true),
        );
        await waterRepo.logWater(600, mealContext: 'morning hydrate');
        await vm.loadWaterData();
      });

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: WaterHubScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('goal reached today'), findsOneWidget);
      expect(find.textContaining('+0 ml'), findsNothing);
    });

    testWidgets('ActivityLogScreen renders -- instead of fake 100% when zero doses recorded',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final waterRepo = deps.waterRepo;
      final medRepo = deps.medicineRepo;
      final dashVm = DashboardViewModel(dependencies: deps, medRepo: medRepo, waterRepo: waterRepo);
      final logVm = ActivityLogViewModel(
        medRepo: medRepo,
        waterRepo: waterRepo,
      );
      addTearDown(() async {
        logVm.dispose();
        dashVm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await deps.dbService.initializeCleanVault(
          const UserSettings(hasCompletedOnboarding: true),
        );
        await waterRepo.logWater(250, mealContext: 'quick');
        await dashVm.loadDashboard();
      });

      expect(logVm.complianceRate, isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: ActivityLogScreen(dashboardVm: dashVm),
        ),
      );
      await tester.pump();
      for (int i = 0; i < 30; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump();
        if (find.text('--').evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      expect(find.text('--'), findsOneWidget);
      expect(find.text('100%'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Onboarding welcome screen preserves replay settings cleanly',
        (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final vm = OnboardingViewModel(dependencies: deps);
      addTearDown(() async {
        vm.dispose();
        await disposeScopedTestDependencies(deps);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: OnboardingScreen(viewModel: vm, dependencies: deps, isReplay: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('set up'), findsOneWidget);
      expect(find.text('stored on this phone'), findsOneWidget);
      expect(find.text('add more medicines to your list'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
