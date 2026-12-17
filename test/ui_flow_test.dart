import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  testWidgets('jal aushadhi shell tabs smoke test', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await LocalDbService.instance.database;
      await LocalDbService.instance.getMedicines();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });

    await tester.pumpWidget(const JalAushadhiApp());
    await tester.pump();

    final dashboardScreen = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(() async {
      await dashboardScreen.viewModel.loadDashboard();
    });
    await tester.pump();

    // 1. Verify on 'today' dashboard initially
    expect(find.text('jal aushadhi'), findsOneWidget);
    expect(find.text('water'), findsWidgets);
    expect(find.text('doses'), findsOneWidget);
    expect(find.text('white'), findsOneWidget);

    // 1b. Test White Mode theme toggle
    await tester.tap(find.text('white'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.text('dark'), findsOneWidget); // Header now shows button to switch back to dark

    expect(find.text('taken'), findsWidgets);
    expect(find.text('snooze'), findsWidgets);
    expect(find.text('skip'), findsWidgets);

    // Tap snooze on the first dose
    await tester.tap(find.text('snooze').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    // 2. Tap 'meds' tab
    await tester.tap(find.text('meds').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('lockers'), findsOneWidget);

    // 3. Tap 'water' tab
    await tester.tap(find.text('water').first);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('quick add'), findsOneWidget);

    // 4. Tap 'settings' tab
    await tester.tap(find.text('settings'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('appearance'), findsOneWidget);
    expect(find.text('body metrics'), findsOneWidget);

    // Flush multi-step FakeAsync + FFI SQLite tasks cleanly before closing the DB.
    for (int i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => LocalDbService.instance.closeDatabase());
  });
}
