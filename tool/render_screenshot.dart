import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

void main() {
  testWidgets('capture white mode screenshot and water hub', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final themeController = ThemeController()..setMode(ThemeMode.light);
    final deps = AppDependencies.createDefault(
      dbPathOverride: inMemoryDatabasePath,
      themeController: themeController,
      notificationTestOverride: true,
      widgetTestOverride: true,
    );

    // Set phone viewport dimensions (390 x 844, 2x scale)
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await deps.dbService.database;
      await deps.dbService.getMedicines();
    });

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: JalAushadhiApp(hasCompletedOnboarding: true, dependencies: deps),
      ),
    );
    await tester.pump();

    final dashboardScreen = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(() async {
      await dashboardScreen.viewModel.loadDashboard();
    });
    await tester.pump();

    final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_shot_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    // Capture Dashboard
    late List<int> dashboardPng;
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();
      dashboardPng = pngBytes;

      final file = File('${tempDir.path}/jal_aushadhi_dashboard.png');
      await file.writeAsBytes(pngBytes);
    });
    expect(find.text('jal aushadhi'), findsOneWidget);
    expect(dashboardPng.length, greaterThan(1000));
    expect(dashboardPng.sublist(0, 4), equals(<int>[137, 80, 78, 71]));

    // Switch to water tab (index 2)
    await tester.tap(find.text('water').last);
    await tester.pump();

    final waterScreen = tester.widget<WaterHubScreen>(find.byType(WaterHubScreen));
    await tester.runAsync(() async {
      await waterScreen.viewModel.loadWaterData();
    });
    await tester.pump();

    // Capture Water Hub
    late List<int> waterPng;
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();
      waterPng = pngBytes;

      final file = File('${tempDir.path}/jal_aushadhi_water_hub.png');
      await file.writeAsBytes(pngBytes);
    });
    expect(find.byType(WaterHubScreen), findsOneWidget);
    expect(find.text('quick add'), findsOneWidget);
    expect(waterPng.length, greaterThan(1000));
    expect(waterPng.sublist(0, 4), equals(<int>[137, 80, 78, 71]));
    expect(tester.takeException(), isNull);

    for (int i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.runAsync(deps.dbService.closeDatabase);
    themeController.dispose();
  });
}
