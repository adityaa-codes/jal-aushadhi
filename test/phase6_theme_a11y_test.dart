import 'dart:math' as math;
import 'dart:ui' show Tristate;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/services/backup_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_colors.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'package:jal_aushadhi/ui/core/widgets/compact_chip.dart';
import 'package:jal_aushadhi/ui/core/widgets/compact_switch.dart';
import 'package:jal_aushadhi/ui/core/widgets/dose_toggle_group.dart';
import 'package:jal_aushadhi/ui/core/widgets/focusable_surface.dart';
import 'package:jal_aushadhi/ui/core/widgets/tactile_pressable.dart';
import 'package:jal_aushadhi/ui/core/widgets/themed_time_picker.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/activity_log_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/view_models/dashboard_view_model.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/activity_log_screen.dart';
import 'package:jal_aushadhi/ui/features/dashboard/views/dashboard_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/view_models/medicine_view_model.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/add_medicine_modal.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/medicine_locker_screen.dart';
import 'package:jal_aushadhi/ui/features/medicine/views/widgets/medicine_locker_dialogs.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/battery_optimization_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/confirm_clear_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/developer_contact_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/export_complete_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/medical_disclaimer_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/privacy_policy_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/restore_backup_dialog.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/restore_progress_modal.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/shell/view_models/vault_lock_view_model.dart';
import 'package:jal_aushadhi/ui/features/shell/views/vault_lock_gate_view.dart';
import 'package:jal_aushadhi/ui/features/water/view_models/water_view_model.dart';
import 'package:jal_aushadhi/ui/features/water/views/water_hub_screen.dart';
import 'package:jal_aushadhi/ui/features/water/views/widgets/water_weekly_trend_card.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

Widget _wrapHarness(
  Widget child, {
  required ThemeMode themeMode,
  double textScale = 1.0,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    key: ValueKey<ThemeMode>(themeMode),
    theme: AppTheme.lightTheme,
    darkTheme: AppTheme.darkTheme,
    themeMode: themeMode,
    themeAnimationDuration:
        disableAnimations ? Duration.zero : const Duration(milliseconds: 280),
    builder: (context, widget) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: widget ?? const SizedBox.shrink(),
      );
    },
    home: child,
  );
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 6 Theme Integrity, Contrast, Responsive Layout & Reduced Motion', () {
    testWidgets('ThemeController observes platform brightness changes in system mode and removes observer on dispose', (tester) async {
      final controller = ThemeController();
      expect(controller.isObservingPlatformBrightness, isTrue);
      expect(controller.themeMode, equals(ThemeMode.system));

      var notifyCount = 0;
      controller.addListener(() => notifyCount++);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      expect(notifyCount, equals(1));
      expect(controller.isDarkMode, isTrue);

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      expect(notifyCount, equals(2));
      expect(controller.isDarkMode, isFalse);

      controller.setMode(ThemeMode.dark);
      notifyCount = 0;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
      expect(notifyCount, equals(0));

      controller.dispose();
      expect(controller.isObservingPlatformBrightness, isFalse);
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
    });

    test('Dark and Light ColorSchemes and CompactChip surfaces satisfy WCAG AA contrast and focused border widths', () {
      for (final theme in [AppTheme.darkTheme, AppTheme.lightTheme]) {
        expect(
          _contrastRatio(theme.colorScheme.onError, theme.colorScheme.error),
          greaterThanOrEqualTo(4.5),
          reason: '${theme.brightness} ColorScheme onError contrast',
        );
        expect(
          theme.inputDecorationTheme.focusedBorder?.borderSide.width,
          equals(2.0),
        );
        expect(
          theme.inputDecorationTheme.focusedErrorBorder?.borderSide.width,
          equals(2.0),
        );
      }

      for (final tokens in [AppColorTokens.dark, AppColorTokens.light]) {
        for (final accent in [
          tokens.slateBlue,
          tokens.sage,
          tokens.alertAmber,
          tokens.alertRed,
        ]) {
          final chipBg = Color.alphaBlend(
            accent.withValues(alpha: 0.14),
            tokens.surface,
          );
          expect(
            _contrastRatio(accent, chipBg),
            greaterThanOrEqualTo(4.5),
            reason: 'CompactChip contrast on ${tokens.surface} for accent $accent',
          );
        }
      }
    });

    test('AppTypography does not bake static dark/light colors when omitted', () {
      expect(AppTypography.mono().color, isNull);
      expect(AppTypography.sans().color, isNull);
      expect(AppTypography.displayStat.color, isNull);
      expect(AppTypography.headlineSmall.color, isNull);
      expect(AppTypography.bodySmall.color, isNull);
      expect(AppTypography.labelMono.color, isNull);
    });

    testWidgets('WaterWeeklyTrendCard renders 0.0 heightFactor for 0 ml days and preserves semantics', (tester) async {
      late AppDependencies deps;
      late WaterViewModel vm;
      await tester.runAsync(() async {
        deps = AppDependencies.createDefault(
          dbPathOverride: inMemoryDatabasePath,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        await deps.dbService.database;
        await deps.settingsRepo.clearAll();
        vm = WaterViewModel(dependencies: deps);
        await vm.loadWaterData();
      });
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        _wrapHarness(
          Scaffold(body: WaterWeeklyTrendCard(viewModel: vm)),
          themeMode: ThemeMode.light,
        ),
      );
      await tester.pumpAndSettle();

      final boxes = tester.widgetList<FractionallySizedBox>(
        find.byType(FractionallySizedBox),
      );
      expect(boxes, isNotEmpty);
      expect(boxes.every((b) => b.heightFactor == 0.0), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(deps.dbService.closeDatabase);
    });

    testWidgets('Reduced motion disables animated durations across interactive widgets', (tester) async {
      await tester.pumpWidget(
        _wrapHarness(
          Scaffold(
            body: Column(
              children: [
                CompactChip(label: 'daily', isSelected: true, onTap: () {}),
                DoseToggleGroup(currentAction: 'taken', onToggle: (_) {}),
              ],
            ),
          ),
          themeMode: ThemeMode.light,
          disableAnimations: true,
        ),
      );
      await tester.pump();

      final animatedContainers = tester.widgetList<AnimatedContainer>(
        find.byType(AnimatedContainer),
      );
      expect(animatedContainers, isNotEmpty);
      expect(
        animatedContainers.every((c) => c.duration == Duration.zero),
        isTrue,
      );
    });

    testWidgets('All primary screens, modals, and onboarding steps fit 320x640 at 2.0x textScale in Light & Dark modes without overflow or a11y failures', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late DashboardViewModel dashboardVm;
      late MedicineViewModel medicineVm;
      late WaterViewModel waterVm;
      late SettingsViewModel settingsVm;
      late ActivityLogViewModel activityVm;

      await tester.runAsync(() async {
        deps = AppDependencies.createDefault(
          dbPathOverride: inMemoryDatabasePath,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        await deps.dbService.database;
        await deps.settingsRepo.saveSettings(
          const UserSettings(hasCompletedOnboarding: true),
        );
        await deps.medicineRepo.addMedicine(
          Medicine(
            id: 'p6_med',
            name: 'Metformin Extended Release',
            dosage: '500',
            unit: 'mg',
            scheduledTime: '08:00',
            foodTiming: 'after food',
            currentStock: 3,
            refillThreshold: 7,
            totalQuantity: 30,
            isCritical: true,
            createdAt: DateTime(2026, 6, 1),
          ),
        );
        await deps.waterRepo.logWater(
          300,
          mealContext: 'breakfast',
          timestamp: DateTime(2026, 6, 15, 8, 5),
        );

        dashboardVm = DashboardViewModel(dependencies: deps);
        medicineVm = MedicineViewModel(dependencies: deps);
        waterVm = WaterViewModel(dependencies: deps);
        settingsVm = SettingsViewModel(dependencies: deps);
        activityVm = ActivityLogViewModel(
          medRepo: deps.medicineRepo,
          waterRepo: deps.waterRepo,
          logWaterUseCase: deps.logWaterUseCase,
          undoDoseUseCase: deps.undoDoseUseCase,
        );

        await Future.wait<void>([
          dashboardVm.loadDashboard(),
          medicineVm.loadMedicines(),
          waterVm.loadWaterData(),
          settingsVm.loadSettings(),
          activityVm.loadData(),
        ]);
      });
      addTearDown(dashboardVm.dispose);
      addTearDown(medicineVm.dispose);
      addTearDown(waterVm.dispose);
      addTearDown(settingsVm.dispose);
      addTearDown(activityVm.dispose);

      Future<void> checkScreen(Widget widget, String label, ThemeMode mode) async {
        await tester.pumpWidget(
          _wrapHarness(
            widget,
            themeMode: mode,
            textScale: 2.0,
            disableAnimations: true,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final handle = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          handle.dispose();
        }
        final ex = tester.takeException();
        expect(
          ex,
          isNull,
          reason:
              '$label (${mode.name}) overflowed or threw at 320x640 @ 2.0x: '
              '${ex is FlutterError ? ex.toStringDeep() : ex}',
        );
      }

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await checkScreen(
          DashboardScreen(
            viewModel: dashboardVm,
            onNavigateToMeds: () {},
            onNavigateToWater: () {},
          ),
          'DashboardScreen',
          mode,
        );
        await checkScreen(
          MedicineLockerScreen(viewModel: medicineVm),
          'MedicineLockerScreen',
          mode,
        );
        await checkScreen(
          WaterHubScreen(viewModel: waterVm),
          'WaterHubScreen',
          mode,
        );
        await checkScreen(
          SettingsScreen(viewModel: settingsVm, dependencies: deps),
          'SettingsScreen',
          mode,
        );
        await checkScreen(
          ActivityLogScreen(
            dashboardVm: dashboardVm,
            viewModel: activityVm,
          ),
          'ActivityLogScreen',
          mode,
        );
        await checkScreen(
          Scaffold(body: MedicineFormModal(onSave: (_) async {})),
          'MedicineFormModal',
          mode,
        );
      }

      for (int step = 0; step < OnboardingViewModel.totalSteps; step++) {
        final onbVm = OnboardingViewModel(
          dependencies: deps,
          initialStep: step,
        );
        addTearDown(onbVm.dispose);
        await checkScreen(
          OnboardingScreen(
            key: ValueKey('p6_onb_$step'),
            viewModel: onbVm,
            dependencies: deps,
          ),
          'OnboardingStep$step',
          ThemeMode.light,
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(deps.dbService.closeDatabase);
    });

    testWidgets('showThemedTimeOfDayPicker preserves M3 surfaceContainer and error contrast in light and dark modes', (tester) async {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await tester.pumpWidget(
          _wrapHarness(
            Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => showThemedTimeOfDayPicker(
                      ctx,
                      initialTime: const TimeOfDay(hour: 8, minute: 30),
                    ),
                    child: const Text('open picker'),
                  ),
                ),
              ),
            ),
            themeMode: mode,
            disableAnimations: true,
          ),
        );

        await tester.tap(find.text('open picker'));
        await tester.pumpAndSettle();

        final pickerTheme = tester.widget<Theme>(
          find
              .ancestor(
                of: find.byType(TimePickerDialog),
                matching: find.byType(Theme),
              )
              .first,
        );
        final scheme = pickerTheme.data.colorScheme;
        expect(
          _contrastRatio(scheme.onSurface, scheme.surfaceContainerHigh),
          greaterThanOrEqualTo(4.5),
          reason: '${mode.name} TimePicker surfaceContainerHigh contrast',
        );
        expect(
          _contrastRatio(scheme.onSurface, scheme.surfaceContainerHighest),
          greaterThanOrEqualTo(4.5),
          reason: '${mode.name} TimePicker surfaceContainerHighest contrast',
        );
        expect(
          _contrastRatio(scheme.onError, scheme.error),
          greaterThanOrEqualTo(4.5),
          reason: '${mode.name} TimePicker onError contrast',
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('Dialogs and modals fit 320x640 at 2.0x textScale in Light & Dark modes without overflow or contrast failures', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      late AppDependencies deps;
      late SettingsViewModel settingsVm;
      await tester.runAsync(() async {
        deps = AppDependencies.createDefault(
          dbPathOverride: inMemoryDatabasePath,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        await deps.dbService.database;
        await deps.settingsRepo.saveSettings(
          const UserSettings(hasCompletedOnboarding: true),
        );
        settingsVm = SettingsViewModel(dependencies: deps);
        await settingsVm.loadSettings();
      });
      addTearDown(settingsVm.dispose);

      final sampleMedicine = Medicine(
        id: 'dialog_med',
        name: 'Metformin Extended Release',
        dosage: '500',
        unit: 'mg',
        scheduledTime: '08:00',
        foodTiming: 'after food',
        currentStock: 3,
        refillThreshold: 7,
        totalQuantity: 30,
        isCritical: true,
        createdAt: DateTime(2026, 6, 1),
      );
      final sampleExport = VaultExportDetails(
        jsonString: '{"version":1}',
        checksum: 'abcdef0123456789abcdef0123456789abcdef0123456789',
        fileName: 'jal_aushadhi_backup_2026.json',
        byteLength: 1280,
        medicineCount: 1,
        doseLogCount: 2,
        waterLogCount: 3,
        exportedAt: DateTime(2026, 6, 15, 9, 0),
      );

      Future<void> verifyDialogOpener(
        String label,
        ThemeMode mode,
        void Function(BuildContext ctx) openDialog,
      ) async {
        await tester.pumpWidget(
          _wrapHarness(
            Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: ElevatedButton(
                    onPressed: () => openDialog(ctx),
                    child: const Text('trigger'),
                  ),
                ),
              ),
            ),
            themeMode: mode,
            textScale: 2.0,
            disableAnimations: true,
          ),
        );
        await tester.tap(find.text('trigger'));
        await tester.pumpAndSettle();

        final handle = tester.ensureSemantics();
        try {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          handle.dispose();
        }
        final ex = tester.takeException();
        expect(ex, isNull, reason: '$label (${mode.name}) overflow/error: $ex');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        await verifyDialogOpener(
          'DeveloperContactDialog',
          mode,
          (ctx) => showDeveloperContactDialog(ctx, viewModel: settingsVm),
        );
        await verifyDialogOpener(
          'ExportCompleteDialog',
          mode,
          (ctx) => showExportCompleteDialog(
            ctx,
            sampleExport,
            viewModel: settingsVm,
          ),
        );
        await verifyDialogOpener(
          'RefillDialog',
          mode,
          (ctx) => showMedicineRefillDialog(ctx, medicine: sampleMedicine),
        );
        await verifyDialogOpener(
          'ConfirmClearDialog',
          mode,
          (ctx) => showConfirmClearDialog(
            ctx,
            viewModel: settingsVm,
            onCleared: () {},
          ),
        );
        await verifyDialogOpener(
          'RestoreBackupDialog',
          mode,
          (ctx) => showRestoreBackupDialog(
            ctx,
            viewModel: settingsVm,
            onVerifiedPayload: (_) {},
          ),
        );
        await verifyDialogOpener(
          'BatteryOptimizationDialog',
          mode,
          (ctx) => showBatteryOptimizationDialog(ctx, viewModel: settingsVm),
        );
        await verifyDialogOpener(
          'PrivacyPolicyDialog',
          mode,
          (ctx) => showPrivacyPolicyDialog(ctx, viewModel: settingsVm),
        );
        await verifyDialogOpener(
          'MedicalDisclaimerDialog',
          mode,
          showMedicalDisclaimerDialog,
        );
      }

      await tester.pumpWidget(
        _wrapHarness(
          Scaffold(
            body: RestoreProgressModal(
              viewModel: settingsVm,
              payload: 'not-valid-json',
              onVaultRestored: () {},
            ),
          ),
          themeMode: ThemeMode.dark,
          textScale: 2.0,
          disableAnimations: true,
        ),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.text('restore failed'), findsAtLeastNWidgets(1));
      expect(find.text('close'), findsOneWidget);
      final modalSemantics = tester.ensureSemantics();
      try {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      } finally {
        modalSemantics.dispose();
      }
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(deps.dbService.closeDatabase);
    });

    testWidgets('TactilePressable exposes disabled semantics when onTap is null, CompactSwitch focus outline contrasts, and VaultLockGateView blocks pop when locked', (tester) async {
      await tester.pumpWidget(
        _wrapHarness(
          Scaffold(
            body: Column(
              children: [
                const TactilePressable(
                  semanticLabel: 'Disabled trigger',
                  onTap: null,
                  child: SizedBox(width: 48, height: 48, child: Text('off')),
                ),
                CompactSwitch(
                  semanticLabel: 'Focus switch',
                  value: false,
                  onChanged: (_) {},
                ),
                FocusableSurface(
                  semanticLabel: 'Focused action',
                  onTap: () {},
                  child: const Text('tap'),
                ),
              ],
            ),
          ),
          themeMode: ThemeMode.dark,
          disableAnimations: true,
        ),
      );

      final semanticsHandle = tester.ensureSemantics();
      try {
        final node = tester.getSemantics(find.bySemanticsLabel('Disabled trigger'));
        expect(node.flagsCollection.isButton, isTrue);
        expect(node.flagsCollection.isEnabled, equals(Tristate.isFalse));
      } finally {
        semanticsHandle.dispose();
      }

      final sw = tester.widget<Switch>(find.byType(Switch));
      final focusedOutline = sw.trackOutlineColor!.resolve({WidgetState.focused});
      expect(
        _contrastRatio(focusedOutline!, AppColorTokens.dark.surface),
        greaterThanOrEqualTo(3.0),
      );

      late AppDependencies deps;
      late VaultLockViewModel lockVm;
      await tester.runAsync(() async {
        deps = AppDependencies.createDefault(
          dbPathOverride: inMemoryDatabasePath,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        await deps.dbService.database;
        lockVm = VaultLockViewModel(
          settingsRepo: deps.settingsRepo,
          biometricService: deps.biometricService,
          notificationService: deps.notificationService,
          widgetSyncService: deps.widgetSyncService,
          isGateActive: true,
          initialBiometricLockEnabled: true,
        );
      });
      addTearDown(lockVm.dispose);

      await tester.pumpWidget(
        _wrapHarness(
          VaultLockGateView(
            viewModel: lockVm,
            child: const Scaffold(body: Text('secret vault')),
          ),
          themeMode: ThemeMode.dark,
          disableAnimations: true,
        ),
      );

      final popScope = tester.widget<PopScope>(find.byType(PopScope));
      expect(popScope.canPop, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(deps.dbService.closeDatabase);
    });
  });
}
