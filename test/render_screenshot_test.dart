import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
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
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);

    // Set phone viewport dimensions (390 x 844, 2x scale)
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    ThemeController.instance.setMode(ThemeMode.light);

    await tester.runAsync(() async {
      await LocalDbService.instance.database;
      await LocalDbService.instance.getMedicines();
    });

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: const JalAushadhiApp(),
      ),
    );
    await tester.pump();

    final dashboardScreen = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(() async {
      await dashboardScreen.viewModel.loadDashboard();
    });
    await tester.pump();

    // Capture Dashboard
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final file = File('${Directory.systemTemp.path}/jal_aushadhi_dashboard.png');
      await file.writeAsBytes(pngBytes);
    });

    // Switch to water tab (index 2)
    await tester.tap(find.text('water').last);
    await tester.pump();

    final waterScreen = tester.widget<WaterHubScreen>(find.byType(WaterHubScreen));
    await tester.runAsync(() async {
      await waterScreen.viewModel.loadWaterData();
    });
    await tester.pump();

    // Capture Water Hub
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final file = File('${Directory.systemTemp.path}/jal_aushadhi_water_hub.png');
      await file.writeAsBytes(pngBytes);
    });

    await tester.pump(const Duration(seconds: 11));
  });
}
