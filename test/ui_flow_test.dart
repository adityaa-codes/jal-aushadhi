import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('jal aushadhi shell tabs smoke test', (WidgetTester tester) async {
    final deps = createScopedTestDependencies();
    addTearDown(() => disposeScopedTestDependencies(deps));

    await tester.runAsync(() async {
      await deps.dbService.database;
      await deps.dbService.getMedicines();
    });

    await tester.pumpWidget(JalAushadhiApp(dependencies: deps));
    await tester.pump();

    final dashboardScreen = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(() async {
      await dashboardScreen.viewModel.loadDashboard();
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 1. Verify on 'today' dashboard initially (calm greeting + history button + take action)
    expect(find.byTooltip('activity history'), findsOneWidget);
    expect(find.text('take'), findsWidgets);

    // 2. Tap 'meds' tab
    await tester.tap(find.text('meds').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('doctor pdf summary'), findsOneWidget);
    expect(find.text('add'), findsOneWidget);

    // 3. Tap 'water' tab
    await tester.tap(find.text('water').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('today rhythm'), findsOneWidget);
    expect(find.byTooltip('goal and schedule'), findsOneWidget);

    // 4. Tap 'settings' tab and verify inline theme switcher
    await tester.tap(find.text('settings'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('reminders & sound'), findsOneWidget);
    expect(find.text('dark'), findsOneWidget);
    expect(find.text('light'), findsOneWidget);
    expect(find.text('system'), findsOneWidget);
    await tester.tap(find.text('light'));
    await tester.pump(const Duration(milliseconds: 200));

    // Flush multi-step FakeAsync + FFI SQLite tasks cleanly before closing the DB.
    for (int i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
