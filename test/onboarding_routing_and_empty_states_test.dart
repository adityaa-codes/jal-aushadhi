import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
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

  group('Main Routing & Onboarding Gate Tests', () {
    testWidgets('shows OnboardingScreen when hasCompletedOnboarding is false', (WidgetTester tester) async {
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await tester.pumpWidget(const JalAushadhiApp(hasCompletedOnboarding: false));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      });

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.byType(MainShellScreen), findsNothing);
    });

    testWidgets('shows MainShellScreen when hasCompletedOnboarding is true', (WidgetTester tester) async {
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await tester.pumpWidget(const JalAushadhiApp(hasCompletedOnboarding: true));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      });

      expect(find.byType(MainShellScreen), findsOneWidget);
      expect(find.byType(OnboardingScreen), findsNothing);
    });

    testWidgets('completing onboarding from root routes cleanly to MainShellScreen', (WidgetTester tester) async {
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await tester.pumpWidget(const JalAushadhiApp(hasCompletedOnboarding: false));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();

        final onboardingScreen = tester.widget<OnboardingScreen>(find.byType(OnboardingScreen));
        expect(onboardingScreen.onComplete, isNotNull);

        // Invoke onComplete callback to trigger transition
        onboardingScreen.onComplete!();
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
      });

      expect(find.byType(MainShellScreen), findsOneWidget);
    });
  });

  group('Settings Screen Walkthrough Replay Tests', () {
    testWidgets('displays replay onboarding walkthrough tile under about & legal section', (WidgetTester tester) async {
      final settingsVm = SettingsViewModel();
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await settingsVm.loadSettings();
      });

      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('replay onboarding walkthrough'), findsOneWidget);
      expect(find.text('about & legal compliance'), findsOneWidget);
    });

    testWidgets('tapping replay onboarding walkthrough navigates to OnboardingScreen in replay mode', (WidgetTester tester) async {
      final settingsVm = SettingsViewModel();
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await settingsVm.loadSettings();
      });

      tester.view.physicalSize = const Size(1080, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(viewModel: settingsVm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final replayTileFinder = find.text('replay onboarding walkthrough');
      expect(replayTileFinder, findsOneWidget);
      await tester.tap(replayTileFinder);
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      final onboarding = tester.widget<OnboardingScreen>(find.byType(OnboardingScreen));
      expect(onboarding.isReplay, isTrue);
    });
  });

  group('Dashboard Screen Empty State Tests', () {
    testWidgets('displays welcoming clinical card when upcomingMeds is empty', (WidgetTester tester) async {
      final dashboardVm = DashboardViewModel();
      await tester.runAsync(() async {
        final db = await LocalDbService.instance.database;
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

      expect(find.text('[+] add your first medicine to locker'), findsOneWidget);
      expect(find.text('locker is empty'), findsOneWidget);
    });

    testWidgets('tapping [+] add your first medicine to locker opens AddMedicineModal', (WidgetTester tester) async {
      final dashboardVm = DashboardViewModel();
      await tester.runAsync(() async {
        final db = await LocalDbService.instance.database;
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

      final addBtnFinder = find.text('[+] add your first medicine to locker');
      expect(addBtnFinder, findsOneWidget);
      await tester.tap(addBtnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AddMedicineModal), findsOneWidget);
    });
  });

  group('Medicine Locker Screen Empty State Tests', () {
    testWidgets('displays educational card with clinical features when locker is empty', (WidgetTester tester) async {
      final medicineVm = MedicineViewModel();
      await tester.runAsync(() async {
        final db = await LocalDbService.instance.database;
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

      expect(find.text('medicine vault is empty'), findsOneWidget);
      expect(find.text('food-synchronized reminders'), findsOneWidget);
      expect(find.text('critical wake alarms'), findsOneWidget);
      expect(find.text('auto inventory tracking'), findsOneWidget);
      expect(find.text('+ add medicine'), findsOneWidget);
    });

    testWidgets('tapping + add medicine opens AddMedicineModal', (WidgetTester tester) async {
      final medicineVm = MedicineViewModel();
      await tester.runAsync(() async {
        final db = await LocalDbService.instance.database;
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

      final addBtnFinder = find.text('+ add medicine');
      expect(addBtnFinder, findsOneWidget);
      await tester.tap(addBtnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(AddMedicineModal), findsOneWidget);
    });
  });
}
