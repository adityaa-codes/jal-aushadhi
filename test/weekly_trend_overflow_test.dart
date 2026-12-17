import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() async {
    await LocalDbService.instance.closeDatabase();
  });

  group('7-Day Trend Chart Overflow & Resilience Tests', () {
    testWidgets('renders 7-day trend without any overflow across extreme data and font scales',
        (WidgetTester tester) async {
      await tester.runAsync(() async {
        LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);

        // Seed 7 days of logs with extreme values (0 to 6000ml)
        final now = DateTime.now();
        for (int i = 0; i < 7; i++) {
          final dayTime = now.subtract(Duration(days: i));
          await LocalDbService.instance.insertWaterLog(
            WaterLog(
              id: 'log_$i',
              amountMl: (i == 0 ? 5000 : (i * 750)),
              timestamp: dayTime,
              mealContext: 'test_$i',
            ),
          );
        }
      });

      // Test multiple screen resolutions and accessibility font scales
      final testCases = [
        {'size': const Size(320, 600), 'scale': 1.0, 'name': 'compact phone'},
        {'size': const Size(390, 844), 'scale': 1.0, 'name': 'standard phone'},
        {'size': const Size(390, 844), 'scale': 1.5, 'name': 'accessibility large font (1.5x)'},
        {'size': const Size(360, 640), 'scale': 1.75, 'name': 'extreme accessibility scale (1.75x)'},
      ];

      for (final tc in testCases) {
        final size = tc['size'] as Size;
        final textScale = tc['scale'] as double;

        tester.view.physicalSize = Size(size.width * 2, size.height * 2);
        tester.view.devicePixelRatio = 2.0;

        final vm = WaterViewModel();
        await tester.runAsync(() async {
          await vm.loadWaterData();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(textScale),
              ),
              child: Scaffold(
                body: WaterHubScreen(viewModel: vm),
              ),
            ),
          ),
        );

        // Scroll to 7-day trend chart
        await tester.scrollUntilVisible(
          find.text('7-day trend'),
          300.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();

        // Verify no RenderFlex or any other layout exceptions occurred
        expect(tester.takeException(), isNull,
            reason: 'RenderFlex overflow occurred on ${tc['name']}!');

        // Verify the 7-day trend section and bars rendered
        expect(find.text('7-day trend'), findsOneWidget);
        expect(find.byType(FractionallySizedBox), findsWidgets);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await LocalDbService.instance.closeDatabase();
      });
    });
  });
}
