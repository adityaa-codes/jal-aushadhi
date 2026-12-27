import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/partner/view_models/partner_view_model.dart';
import 'package:jal_aushadhi/ui/features/partner/views/partner_auth_screen.dart';
import 'package:jal_aushadhi/ui/features/partner/views/partner_hub_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var loaded = 0;
  for (final path in paths) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = await file.readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
      loaded++;
    }
  }
  if (loaded > 0) {
    await loader.load();
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Keep true so AppTypography uses SpaceMono and bind sans text to Roboto
    // instead of the flutter_test Ahem fallback when fontFamily is null.
    AppTypography.useGoogleFonts = true;
    AppTypography.sansFontFamily = 'Roboto';

    final flutterRoot =
        Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter';
    final fontsDir = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _loadFont('MaterialIcons', ['$fontsDir/MaterialIcons-Regular.otf']);
    await _loadFont('Roboto', [
      '$fontsDir/Roboto-Regular.ttf',
      '$fontsDir/Roboto-Medium.ttf',
      '$fontsDir/Roboto-Bold.ttf',
    ]);
    await _loadFont('SpaceMono', [
      'assets/fonts/SpaceMono-Regular.ttf',
      'assets/fonts/SpaceMono-Bold.ttf',
      'assets/fonts/SpaceMono-Italic.ttf',
      'assets/fonts/SpaceMono-BoldItalic.ttf',
    ]);
    await _loadFont('monospace', [
      'assets/fonts/SpaceMono-Regular.ttf',
      'assets/fonts/SpaceMono-Bold.ttf',
    ]);

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('render dark-mode screenshots for Pages and README', (
    WidgetTester tester,
  ) async {
    final outPath = Platform.environment['SCREENSHOT_OUT_DIR'] ??
        'docs/screenshots';
    final outDir = Directory(outPath)..createSync(recursive: true);

    final themeController = ThemeController()..setMode(ThemeMode.dark);
    final deps = AppDependencies.createDefault(
      dbPathOverride: inMemoryDatabasePath,
      themeController: themeController,
      notificationTestOverride: true,
      widgetTestOverride: true,
    );

    tester.view.physicalSize = const Size(784, 1748);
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

    Future<void> capture(String filename) async {
      late List<int> bytes;
      await tester.runAsync(() async {
        final boundary = boundaryKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        bytes = data!.buffer.asUint8List();
        await File('${outDir.path}/$filename').writeAsBytes(bytes);
      });
      expect(bytes.length, greaterThan(5000));
      expect(bytes.sublist(0, 4), equals(<int>[137, 80, 78, 71]));
    }

    // 1. Today / Dashboard
    final dashboard = tester.widget<DashboardScreen>(find.byType(DashboardScreen));
    await tester.runAsync(dashboard.viewModel.loadDashboard);
    await tester.pump(const Duration(milliseconds: 300));
    await capture('today.png');

    // 2. Medicine Locker
    await tester.tap(find.text('meds').first);
    await tester.pump(const Duration(milliseconds: 300));
    final meds =
        tester.widget<MedicineLockerScreen>(find.byType(MedicineLockerScreen));
    await tester.runAsync(meds.viewModel.loadMedicines);
    await tester.pump(const Duration(milliseconds: 300));
    await capture('meds.png');

    // 3. Water Hub
    await tester.tap(find.text('water').first);
    await tester.pump(const Duration(milliseconds: 300));
    final water = tester.widget<WaterHubScreen>(find.byType(WaterHubScreen));
    await tester.runAsync(water.viewModel.loadWaterData);
    await tester.pump(const Duration(milliseconds: 300));
    await capture('water.png');

    // 4. Settings
    await tester.tap(find.text('settings'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await capture('settings.png');

    // 5. Partner Mode Hub (offline by default)
    final partnerVm = PartnerViewModel(dependencies: deps);
    await tester.runAsync(partnerVm.loadLocalState);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: PartnerHubScreen(viewModel: partnerVm),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture('partner-hub.png');

    // 6. Partner Mode Sign-In / Create Account / Recovery Code
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: PartnerAuthScreen(viewModel: partnerVm),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await capture('partner-auth.png');

    expect(tester.takeException(), isNull);
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    partnerVm.dispose();
    await tester.runAsync(deps.dbService.closeDatabase);
    themeController.dispose();
  });
}
