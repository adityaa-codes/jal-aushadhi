import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;

    // Load actual fonts for crisp visual rendering
    try {
      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      if (flutterRoot != null) {
        final fontsDir = '$flutterRoot/bin/cache/artifacts/material_fonts';
        final materialIcons = FontLoader('MaterialIcons');
        materialIcons.addFont(
          File('$fontsDir/MaterialIcons-Regular.otf')
              .readAsBytes()
              .then((b) => ByteData.sublistView(b)),
        );
        await materialIcons.load();

        final roboto = FontLoader('Roboto');
        roboto.addFont(
          File('$fontsDir/Roboto-Regular.ttf')
              .readAsBytes()
              .then((b) => ByteData.sublistView(b)),
        );
        await roboto.load();
      }
    } catch (_) {}

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('capture all app screens for visual audit', (WidgetTester tester) async {
    final themeController = ThemeController()..setMode(ThemeMode.light);
    final deps = AppDependencies.createDefault(
      dbPathOverride: inMemoryDatabasePath,
      themeController: themeController,
      notificationTestOverride: true,
      widgetTestOverride: true,
    );

    // Exact phone viewport (392 x 874 logical points, 2.75x density = 1080 x 2404)
    tester.view.physicalSize = const Size(1080, 2404);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final outDir = Directory.systemTemp.createTempSync('jal_aushadhi_screens_');
    addTearDown(() {
      if (outDir.existsSync()) outDir.deleteSync(recursive: true);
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

    Future<void> captureScreen(String name) async {
      late List<int> capturedPng;
      await tester.runAsync(() async {
        final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.75);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        final pngBytes = byteData!.buffer.asUint8List();
        capturedPng = pngBytes;
        final file = File('${outDir.path}/$name.png');
        await file.writeAsBytes(pngBytes);
      });
      expect(capturedPng.length, greaterThan(1000), reason: '$name render must be non-empty PNG');
      expect(capturedPng.sublist(0, 4), equals(<int>[137, 80, 78, 71]));
    }

    // 1. Dashboard (Today Tab)
    final dashboardScreen = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(() async {
      await dashboardScreen.viewModel.loadDashboard();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('jal aushadhi'), findsOneWidget);
    await captureScreen('screen_today');

    // 2. Meds Tab
    await tester.tap(find.text('meds').first);
    await tester.pump(const Duration(milliseconds: 300));
    final medScreen = tester.widget<MedicineLockerScreen>(find.byType(MedicineLockerScreen));
    await tester.runAsync(() async {
      await medScreen.viewModel.loadMedicines();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MedicineLockerScreen), findsOneWidget);
    await captureScreen('screen_meds');

    // 3. Water Hub Tab
    await tester.tap(find.text('water').first);
    await tester.pump(const Duration(milliseconds: 300));
    final waterScreen = tester.widget<WaterHubScreen>(find.byType(WaterHubScreen));
    await tester.runAsync(() async {
      await waterScreen.viewModel.loadWaterData();
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(WaterHubScreen), findsOneWidget);
    expect(find.text('quick add'), findsOneWidget);
    await captureScreen('screen_water');

    // 4. Settings Tab
    await tester.tap(find.text('settings'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('offline vault'), findsOneWidget);
    await captureScreen('screen_settings');

    // 5. Open Add Medicine Modal from Meds tab
    await tester.tap(find.text('meds').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('+ add').first);
    await tester.pumpAndSettle();
    expect(find.text('add medicine'), findsOneWidget);
    await captureScreen('screen_add_medicine_modal');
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
