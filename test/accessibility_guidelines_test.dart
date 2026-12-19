import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/water_log.dart';
import 'package:jal_aushadhi/ui/core/theme/app_colors.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'helpers/test_dependencies.dart';
import 'package:jal_aushadhi/ui/core/widgets/tactile_pressable.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/activity_log_screen.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/view_models/medicine_view_model.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/shell/views/main_shell_screen.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Future<void> _flushDbAndTeardown(
  WidgetTester tester,
  AppDependencies deps,
) async {
  await disposeScopedTestDependencies(deps, tester: tester);
}

Future<AppDependencies> _seedAccessibilityData() async {
  final deps = createScopedTestDependencies();
  final db = await deps.dbService.database;
  await db.delete('dose_logs');
  await db.delete('medicines');
  await db.delete('water_logs');
  final now = DateTime.now();
  await deps.dbService.insertMedicine(
    Medicine(
      id: 'a11y_med_1',
      name: 'metformin',
      dosage: '500',
      unit: 'mg',
      format: 'pill',
      scheduledTime: '08:00',
      foodTiming: 'after food',
      frequency: 'daily',
      currentStock: 4,
      refillThreshold: 7,
      totalQuantity: 30,
      isActive: true,
      isCritical: true,
      createdAt: now,
    ),
  );
  await deps.dbService.insertWaterLog(
    WaterLog(
      id: 'a11y_water_1',
      amountMl: 350,
      timestamp: now,
      mealContext: 'breakfast',
    ),
  );
  return deps;
}

Widget _wrapForA11y(
  Widget child, {
  ThemeMode themeMode = ThemeMode.dark,
  Size size = const Size(412, 915),
  double textScale = 1.0,
  bool disableAnimations = false,
}) {
  ThemeController.instance.setMode(themeMode);
  return MaterialApp(
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: themeMode,
    home: MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        disableAnimations: disableAnimations,
      ),
      child: child,
    ),
  );
}

Future<void> _verifyA11yGuidelines(
  WidgetTester tester,
  String screenName, {
  bool checkScroll = true,
  bool checkContrast = true,
}) async {
  Future<void> checkVisible() async {
    final handle = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      if (checkContrast) {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }
    } finally {
      handle.dispose();
    }
    expect(
      tester.takeException(),
      isNull,
      reason: 'Unexpected layout or runtime exception on $screenName',
    );
  }

  await checkVisible();

  if (checkScroll && find.byType(Scrollable).evaluate().isNotEmpty) {
    final scrollable = find.byType(Scrollable).first;
    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 100));
    await checkVisible();
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() {
    ThemeController.instance.setMode(ThemeMode.dark);
  });

  group('WCAG 2.1 Color Contrast Verification', () {
    test('Dark palette tokens meet WCAG AA text (>= 4.5:1) and border (>= 3.0:1) ratios', () {
      const t = AppColorTokens.dark;

      for (final bg in [t.background, t.surface, t.surfaceElevated]) {
        expect(_contrastRatio(t.textPrimary, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark textPrimary contrast on $bg');
        expect(_contrastRatio(t.textSecondary, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark textSecondary contrast on $bg');
        expect(_contrastRatio(t.textTertiary, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark textTertiary contrast on $bg');
        expect(_contrastRatio(t.slateBlue, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark slateBlue contrast on $bg');
        expect(_contrastRatio(t.sage, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark sage contrast on $bg');
        expect(_contrastRatio(t.alertRed, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark alertRed contrast on $bg');
        expect(_contrastRatio(t.alertAmber, bg), greaterThanOrEqualTo(4.5),
            reason: 'dark alertAmber contrast on $bg');
      }

      // Contrast on muted callout cards
      expect(_contrastRatio(t.slateBlue, t.slateBlueMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.sage, t.sageMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.alertAmber, t.alertAmberMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.alertRed, t.alertRedMuted), greaterThanOrEqualTo(4.5));

      // Primary filled button foreground contrast
      expect(_contrastRatio(t.onPrimary, t.slateBlue), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.sage), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.alertRed), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.alertAmber), greaterThanOrEqualTo(4.5));

      // UI boundary contrast >= 3.0:1
      expect(_contrastRatio(t.border, t.surface), greaterThanOrEqualTo(3.0));
      expect(_contrastRatio(t.border, t.surfaceElevated), greaterThanOrEqualTo(3.0));
    });

    test('Light palette tokens meet WCAG AA text (>= 4.5:1) and border (>= 3.0:1) ratios', () {
      const t = AppColorTokens.light;

      for (final bg in [t.background, t.surface, t.surfaceElevated]) {
        expect(_contrastRatio(t.textPrimary, bg), greaterThanOrEqualTo(4.5),
            reason: 'light textPrimary contrast on $bg');
        expect(_contrastRatio(t.textSecondary, bg), greaterThanOrEqualTo(4.5),
            reason: 'light textSecondary contrast on $bg');
        expect(_contrastRatio(t.textTertiary, bg), greaterThanOrEqualTo(4.5),
            reason: 'light textTertiary contrast on $bg');
        expect(_contrastRatio(t.slateBlue, bg), greaterThanOrEqualTo(4.5),
            reason: 'light slateBlue contrast on $bg');
        expect(_contrastRatio(t.sage, bg), greaterThanOrEqualTo(4.5),
            reason: 'light sage contrast on $bg');
        expect(_contrastRatio(t.alertRed, bg), greaterThanOrEqualTo(4.5),
            reason: 'light alertRed contrast on $bg');
        expect(_contrastRatio(t.alertAmber, bg), greaterThanOrEqualTo(4.5),
            reason: 'light alertAmber contrast on $bg');
      }

      // Contrast on muted callout cards
      expect(_contrastRatio(t.slateBlue, t.slateBlueMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.sage, t.sageMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.alertAmber, t.alertAmberMuted), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.alertRed, t.alertRedMuted), greaterThanOrEqualTo(4.5));

      // White text on solid primary buttons
      expect(_contrastRatio(t.onPrimary, t.slateBlue), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.sage), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.alertRed), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(t.onPrimary, t.alertAmber), greaterThanOrEqualTo(4.5));

      // UI boundary contrast >= 3.0:1
      expect(_contrastRatio(t.border, t.surface), greaterThanOrEqualTo(3.0));
      expect(_contrastRatio(t.border, t.surfaceElevated), greaterThanOrEqualTo(3.0));
    });
  });

  group('Keyboard Navigation & Reduced Motion Tests', () {
    testWidgets('TactilePressable supports keyboard focus highlight, Enter, and Space activation',
        (WidgetTester tester) async {
      int tapCount = 0;

      await tester.pumpWidget(
        _wrapForA11y(
          Scaffold(
            body: Center(
              child: TactilePressable(
                semanticLabel: 'Trigger calibration',
                onTap: () => tapCount++,
                child: const SizedBox(
                  width: 120,
                  height: 48,
                  child: Center(child: Text('calibrate')),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      // Verify focus ring foreground decoration is rendered when focused
      final focusedRing = find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.position == DecorationPosition.foreground,
      );
      expect(focusedRing, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(tapCount, equals(1));

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tapCount, equals(2));
    });

    testWidgets('Reduced motion disables interactive press animation smoothly',
        (WidgetTester tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        _wrapForA11y(
          Scaffold(
            body: Center(
              child: TactilePressable(
                semanticLabel: 'Quick action',
                onTap: () => tapCount++,
                child: const SizedBox(
                  width: 100,
                  height: 48,
                  child: Center(child: Text('go')),
                ),
              ),
            ),
          ),
          disableAnimations: true,
        ),
      );

      await tester.tap(find.text('go'));
      await tester.pump();
      expect(tapCount, equals(1));
      expect(tester.takeException(), isNull);
    });
  });

  group('Screen Accessibility Guidelines (Tap Targets, Labels & Large Text Scale)', () {
    testWidgets('DashboardScreen meets tap target and labeled target guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late DashboardViewModel vm;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
        vm = DashboardViewModel(dependencies: deps);
        await vm.loadDashboard();
      });
      addTearDown(vm.dispose);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapForA11y(
            DashboardScreen(
              key: ValueKey('dash_$mode'),
              viewModel: vm,
              onNavigateToMeds: () {},
              onNavigateToWater: () {},
            ),
            themeMode: mode,
          ),
        );
        await tester.pumpAndSettle();
        await _verifyA11yGuidelines(tester, 'DashboardScreen ($mode)');
      }

      // Extreme font scale check
      await tester.pumpWidget(
        _wrapForA11y(
          DashboardScreen(
            key: const ValueKey('dash_scaled'),
            viewModel: vm,
            onNavigateToMeds: () {},
            onNavigateToWater: () {},
          ),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('MedicineLockerScreen meets tap target and labeled target guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late MedicineViewModel vm;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
        vm = MedicineViewModel(dependencies: deps);
        await vm.loadMedicines();
      });
      addTearDown(vm.dispose);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapForA11y(
            MedicineLockerScreen(key: ValueKey('med_$mode'), viewModel: vm),
            themeMode: mode,
          ),
        );
        await tester.pumpAndSettle();
        await _verifyA11yGuidelines(tester, 'MedicineLockerScreen ($mode)');
      }

      // Extreme font scale check
      await tester.pumpWidget(
        _wrapForA11y(
          MedicineLockerScreen(key: const ValueKey('med_scaled'), viewModel: vm),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('WaterHubScreen meets tap target and labeled target guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late WaterViewModel vm;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
        vm = WaterViewModel(dependencies: deps);
        await vm.loadWaterData();
      });
      addTearDown(vm.dispose);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapForA11y(
            WaterHubScreen(key: ValueKey('water_$mode'), viewModel: vm),
            themeMode: mode,
          ),
        );
        await tester.pumpAndSettle();
        await _verifyA11yGuidelines(tester, 'WaterHubScreen ($mode)');
      }

      await tester.pumpWidget(
        _wrapForA11y(
          WaterHubScreen(key: const ValueKey('water_scaled'), viewModel: vm),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('SettingsScreen meets tap target, labeled target, and 1.75x text scale guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late SettingsViewModel vm;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
        vm = SettingsViewModel(dependencies: deps);
        await vm.loadSettings();
      });
      addTearDown(vm.dispose);

      for (final mode in [ThemeMode.dark, ThemeMode.light]) {
        await tester.pumpWidget(
          _wrapForA11y(
            SettingsScreen(
              key: ValueKey('settings_$mode'),
              viewModel: vm,
              dependencies: deps,
            ),
            themeMode: mode,
          ),
        );
        await tester.pumpAndSettle();
        await _verifyA11yGuidelines(tester, 'SettingsScreen ($mode)');
      }

      // Extreme font scale check across top and lower scrolled sections
      await tester.pumpWidget(
        _wrapForA11y(
          SettingsScreen(
            key: const ValueKey('settings_scaled'),
            viewModel: vm,
            dependencies: deps,
          ),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (int i = 0; i < 4; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('ActivityLogScreen meets tap target, labeled target, and 1.75x text scale guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late DashboardViewModel dashVm;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
        dashVm = DashboardViewModel(dependencies: deps);
        await dashVm.loadDashboard();
      });
      addTearDown(dashVm.dispose);

      await tester.pumpWidget(
        _wrapForA11y(ActivityLogScreen(dashboardVm: dashVm)),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      await _verifyA11yGuidelines(tester, 'ActivityLogScreen');

      await tester.pumpWidget(
        _wrapForA11y(
          ActivityLogScreen(key: const ValueKey('log_scaled'), dashboardVm: dashVm),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('OnboardingScreen steps meet tap target, labeled target, and 1.75x text scale guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final deps = createScopedTestDependencies();
      addTearDown(() => disposeScopedTestDependencies(deps));

      for (int step = 0; step <= 4; step++) {
        final vm = OnboardingViewModel(dependencies: deps, initialStep: step);
        addTearDown(vm.dispose);
        await tester.pumpWidget(
          _wrapForA11y(
            OnboardingScreen(
              key: ValueKey('onb_$step'),
              viewModel: vm,
              dependencies: deps,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _verifyA11yGuidelines(tester, 'OnboardingScreen step $step');
      }

      // Verify Step 4 with custom medicine form expanded
      final step4Vm = OnboardingViewModel(dependencies: deps, initialStep: 4);
      addTearDown(step4Vm.dispose);
      await tester.pumpWidget(
        _wrapForA11y(
          OnboardingScreen(
            key: const ValueKey('onb_4_expanded'),
            viewModel: step4Vm,
            dependencies: deps,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final customMedFinder = find.text('+ custom medicine');
      await tester.ensureVisible(customMedFinder);
      await tester.tap(customMedFinder);
      await tester.pumpAndSettle();
      await _verifyA11yGuidelines(tester, 'OnboardingScreen step 4 expanded');

      // Extreme font scale check across all 5 steps
      for (int step = 0; step <= 4; step++) {
        final scaledVm = OnboardingViewModel(dependencies: deps, initialStep: step);
        addTearDown(scaledVm.dispose);
        await tester.pumpWidget(
          _wrapForA11y(
            OnboardingScreen(
              key: ValueKey('onb_scaled_$step'),
              viewModel: scaledVm,
              dependencies: deps,
            ),
            size: const Size(360, 740),
            textScale: 1.75,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('MainShellScreen navigation bar and biometric gate meet accessibility guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      await tester.runAsync(() async {
        deps = await _seedAccessibilityData();
      });

      await tester.pumpWidget(
        _wrapForA11y(
          MainShellScreen(
            initialBiometricLockEnabled: false,
            dependencies: deps,
          ),
        ),
      );
      await pumpUntilCondition(
        tester,
        () => find.text('jal aushadhi').evaluate().isNotEmpty,
      );
      await drainScopedTestAsync(tester);
      await _verifyA11yGuidelines(tester, 'MainShellScreen unlocked');

      await _flushDbAndTeardown(tester, deps);
    });

    testWidgets('MedicineFormModal meets tap target, label, and 1.75x scale guidelines',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(824, 1830);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        _wrapForA11y(
          Scaffold(
            body: MedicineFormModal(
              onSave: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await _verifyA11yGuidelines(tester, 'MedicineFormModal');

      await tester.pumpWidget(
        _wrapForA11y(
          Scaffold(
            body: MedicineFormModal(
              onSave: (_) async {},
            ),
          ),
          size: const Size(360, 740),
          textScale: 1.75,
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });
  });
}
