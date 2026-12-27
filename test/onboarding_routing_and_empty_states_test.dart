import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/view_models/medicine_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/shell/views/main_shell_screen.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Main Routing & Onboarding Gate Tests', () {
    testWidgets('shows OnboardingScreen when hasCompletedOnboarding is false', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps, tester: tester));

      await tester.runAsync(() => deps.dbService.database);
      await tester.pumpWidget(
        JalAushadhiApp(hasCompletedOnboarding: false, dependencies: deps),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(MainShellScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows MainShellScreen when hasCompletedOnboarding is true', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps, tester: tester));

      await tester.runAsync(() => deps.dbService.database);
      await tester.pumpWidget(
        JalAushadhiApp(hasCompletedOnboarding: true, dependencies: deps),
      );
      await tester.pump();
      await pumpUntilCondition(
        tester,
        () => find.byTooltip('activity history').evaluate().isNotEmpty,
      );
      await drainScopedTestAsync(tester);
      await tester.pumpAndSettle();

      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('completing v2 1-screen welcome routes cleanly to MainShellScreen', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps, tester: tester));

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.runAsync(() => deps.dbService.database);
      await tester.pumpWidget(
        JalAushadhiApp(hasCompletedOnboarding: false, dependencies: deps),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);

      await tester.tap(find.text('set up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('next'));
      await tester.pumpAndSettle();

      final finishBtn = find.text('start tracking');
      expect(finishBtn, findsOneWidget);
      await tester.tap(finishBtn);
      await tester.pump();
      await pumpUntilCondition(
        tester,
        () =>
            find.byType(MainShellScreen).evaluate().isNotEmpty &&
            find.byTooltip('activity history').evaluate().isNotEmpty,
      );
      await drainScopedTestAsync(tester);
      await tester.pumpAndSettle();

      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Settings Screen Walkthrough Replay Tests', () {
    testWidgets('displays replay onboarding walkthrough tile under about & legal section', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final settingsVm = SettingsViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        settingsVm.dispose();
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await settingsVm.loadSettings();
      });

      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm, dependencies: deps),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('setup guide'), findsOneWidget);
      expect(find.text('about & safety'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('tapping setup guide navigates to OnboardingScreen in replay mode', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final settingsVm = SettingsViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        settingsVm.dispose();
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await settingsVm.loadSettings();
      });

      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm, dependencies: deps),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final replayTileFinder = find.text('setup guide');
      expect(replayTileFinder, findsOneWidget);
      await tester.tap(replayTileFinder);
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      final onboarding = tester.widget<OnboardingScreen>(find.byType(OnboardingScreen));
      expect(onboarding.isReplay, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Dashboard Screen Empty State Tests', () {
    testWidgets('displays welcoming clinical card when upcomingMeds is empty', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final dashboardVm = DashboardViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        dashboardVm.dispose();
      });

      await tester.runAsync(() async {
        final db = await deps.dbService.database;
        await db.delete('medicines');
        await db.delete('dose_logs');
        await dashboardVm.loadDashboard();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            viewModel: dashboardVm,
            onNavigateToMeds: () {},
            onNavigateToWater: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('add medicine'), findsOneWidget);
      expect(find.text('no medicines yet'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('tapping add medicine on empty dashboard opens AddMedicineModal', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final dashboardVm = DashboardViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        dashboardVm.dispose();
      });

      await tester.runAsync(() async {
        final db = await deps.dbService.database;
        await db.delete('medicines');
        await db.delete('dose_logs');
        await dashboardVm.loadDashboard();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            viewModel: dashboardVm,
            onNavigateToMeds: () {},
            onNavigateToWater: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final addBtnFinder = find.text('add medicine');
      expect(addBtnFinder, findsOneWidget);
      await tester.tap(addBtnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AddMedicineModal), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Medicine Locker Screen Empty State Tests', () {
    testWidgets('displays educational card with clinical features when locker is empty', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final medicineVm = MedicineViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        medicineVm.dispose();
      });

      await tester.runAsync(() async {
        final db = await deps.dbService.database;
        await db.delete('medicines');
        await db.delete('dose_logs');
        await medicineVm.loadMedicines();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: MedicineLockerScreen(viewModel: medicineVm),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('no medicines yet'), findsOneWidget);
      expect(find.text('tap + add to track doses, stock, and refills'), findsOneWidget);
      expect(find.text('add'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('tapping add opens AddMedicineModal', (WidgetTester tester) async {
      final deps = createScopedTestDependencies();
      final medicineVm = MedicineViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        medicineVm.dispose();
      });

      await tester.runAsync(() async {
        final db = await deps.dbService.database;
        await db.delete('medicines');
        await db.delete('dose_logs');
        await medicineVm.loadMedicines();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: MedicineLockerScreen(viewModel: medicineVm),
        ),
      );
      await tester.pumpAndSettle();

      final addBtnFinder = find.text('add');
      expect(addBtnFinder, findsOneWidget);
      await tester.tap(addBtnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AddMedicineModal), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
