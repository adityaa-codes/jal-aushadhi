import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/activity_log_screen.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('ActivityLogScreen renders, filters, searches, and reverts entries cleanly',
      (WidgetTester tester) async {
    final deps = createScopedTestDependencies();
    final medRepo = deps.medicineRepo;
    final waterRepo = deps.waterRepo;
    final settingsRepo = deps.settingsRepo;
    final vm = DashboardViewModel(
      dependencies: deps,
      medRepo: medRepo,
      waterRepo: waterRepo,
      settingsRepo: settingsRepo,
    );
    addTearDown(() async {
      vm.dispose();
      await disposeScopedTestDependencies(deps);
    });

    await tester.runAsync(() async {
      await deps.dbService.database;
      // Log sample water
      await waterRepo.logWater(300, mealContext: 'morning hydrate');
      await waterRepo.logWater(500, mealContext: 'lunch hydrate');

      // Log sample doses
      final meds = await medRepo.getMedicines();
      if (meds.isNotEmpty) {
        await medRepo.toggleDose(meds[0], 'taken');
        if (meds.length > 1) {
          await medRepo.toggleDose(meds[1], 'snooze');
        }
      }
      await vm.loadDashboard();
    });

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ActivityLogScreen(dashboardVm: vm),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    // 1. Verify App Bar header, collapsed filter pill, & initial items
    expect(find.text('intake log'), findsOneWidget);
    expect(find.text('filter'), findsOneWidget);
    expect(find.text('type'), findsNothing);
    expect(find.text('status'), findsNothing);

    // 2. Summary stats bar shows water and doses
    expect(find.text('water (today)'), findsOneWidget);
    expect(find.text('taken'), findsWidgets);

    // Expand filter panel to inspect type & status rows
    await tester.tap(find.text('filter'));
    await tester.pumpAndSettle();
    expect(find.text('type'), findsOneWidget);
    expect(find.text('status'), findsOneWidget);

    // 3. Verify logged items appear
    expect(find.text('+300 ml water'), findsWidgets);
    expect(find.text('+500 ml water'), findsWidgets);

    // 4. Test Type Filter: 'water only'
    await tester.tap(find.text('water only'));
    await tester.pump();

    expect(find.text('+300 ml water'), findsWidgets);
    expect(find.text('+500 ml water'), findsWidgets);
    // Dose entries should not be visible when filtering water only
    expect(find.text('vitamin b-complex'), findsNothing);

    // 5. Test Type Filter: 'medicine only'
    await tester.tap(find.text('medicine only'));
    await tester.pump();

    expect(find.text('+300 ml water'), findsNothing);
    expect(find.text('+500 ml water'), findsNothing);

    // 6. Test Status Filter: 'snoozed'
    await tester.tap(find.text('snoozed'));
    await tester.pump();
    expect(find.text('snooze'), findsWidgets);

    // 7. Reset filters using App Bar 'clear' button
    expect(find.text('clear'), findsOneWidget);
    await tester.tap(find.text('clear'));
    await tester.pump();

    // All items restored
    expect(find.text('+300 ml water'), findsWidgets);

    // 8. Test Search Bar
    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);

    await tester.enterText(searchField, '500ml');
    await tester.pump();

    expect(find.text('+500 ml water'), findsWidgets);
    expect(find.text('+300 ml water'), findsNothing);

    // Clear search using close icon
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pump();
    expect(find.text('+300 ml water'), findsWidgets);

    // 9. Test Undo / Revert water log
    final undoButtons = find.text('undo');
    expect(undoButtons, findsWidgets);

    await tester.tap(undoButtons.first);
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      if (find.byType(SnackBar).evaluate().isNotEmpty) break;
    }

    // Verify feedback toast appeared
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('DashboardScreen has full log button navigating to ActivityLogScreen',
      (WidgetTester tester) async {
    final deps = createScopedTestDependencies();
    final medRepo = deps.medicineRepo;
    final waterRepo = deps.waterRepo;
    final settingsRepo = deps.settingsRepo;
    final vm = DashboardViewModel(
      dependencies: deps,
      medRepo: medRepo,
      waterRepo: waterRepo,
      settingsRepo: settingsRepo,
    );
    addTearDown(() async {
      vm.dispose();
      await disposeScopedTestDependencies(deps);
    });

    await tester.runAsync(() async {
      await deps.dbService.database;
      await waterRepo.logWater(250, mealContext: 'morning');
      await vm.loadDashboard();
    });

    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          viewModel: vm,
          onNavigateToMeds: () {},
          onNavigateToWater: () {},
        ),
      ),
    );
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
      if (!vm.isLoading) break;
    }
    await tester.pumpAndSettle();

    // Verify header history icon button is present on Dashboard
    final historyBtn = find.byTooltip('activity history');
    expect(historyBtn, findsOneWidget);

    // Tap history icon button to navigate
    await tester.tap(historyBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300)); // route animation
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty &&
          find.text('+250 ml water').evaluate().isNotEmpty) {
        break;
      }
    }

    // Verify navigated to full ActivityLogScreen and initial loadData settled completely
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('intake log'), findsOneWidget);
    expect(find.text('+250 ml water'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
