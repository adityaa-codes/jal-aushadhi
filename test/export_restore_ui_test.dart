import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Widget buildTestSettingsScreen({required SettingsViewModel vm, VoidCallback? onVaultRestored}) {
    return MaterialApp(
      home: Scaffold(
        body: SettingsScreen(
          viewModel: vm,
          onVaultRestored: onVaultRestored,
        ),
      ),
    );
  }

  testWidgets('Export flow creates verified backup, shows export dialog with stats and share option', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final deps = createScopedTestDependencies();
    final vm = SettingsViewModel(dependencies: deps, settingsRepo: deps.settingsRepo);
    addTearDown(() async {
      vm.dispose();
      await disposeScopedTestDependencies(deps);
    });
    await tester.runAsync(() async {
      await deps.dbService.database;
      await vm.loadSettings();
    });

    await tester.pumpWidget(buildTestSettingsScreen(vm: vm));
    await tester.pumpAndSettle();

    final exportBtn = find.text('export');
    await tester.scrollUntilVisible(exportBtn, 300, scrollable: find.byType(Scrollable));
    await tester.pumpAndSettle();

    expect(exportBtn, findsOneWidget);

    await tester.tap(exportBtn);
    await tester.pump();
    for (int i = 0; i < 50; i++) {
      if (find.text('vault backup exported').evaluate().isNotEmpty) break;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Verify the Export Completion dialog is shown
    expect(find.text('vault backup exported'), findsOneWidget);
    expect(find.text('share / save file'), findsOneWidget);
    expect(find.text('done'), findsOneWidget);
    expect(find.textContaining('jal_aushadhi_vault_'), findsOneWidget);

    // Tap Done to dismiss
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(find.text('share / save file'), findsNothing);
  });

  testWidgets('Restore flow opens restore dialog, pastes payload, shows progress modal and completes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    bool vaultReloaded = false;
    final deps = createScopedTestDependencies();
    final vm = SettingsViewModel(dependencies: deps, settingsRepo: deps.settingsRepo);
    addTearDown(() async {
      vm.dispose();
      await disposeScopedTestDependencies(deps);
    });
    late String validBackupJson;

    await tester.runAsync(() async {
      await deps.dbService.database;
      await vm.loadSettings();
      validBackupJson = await deps.backupService.exportVault();
    });

    await tester.pumpWidget(buildTestSettingsScreen(
      vm: vm,
      onVaultRestored: () {
        vaultReloaded = true;
      },
    ));
    await tester.pumpAndSettle();

    final restoreBtn = find.text('restore');
    await tester.scrollUntilVisible(restoreBtn, 300, scrollable: find.byType(Scrollable));
    await tester.pumpAndSettle();

    expect(restoreBtn, findsOneWidget);
    await tester.tap(restoreBtn);
    await tester.pumpAndSettle();

    // Check restore dialog appears
    expect(find.text('restore vault backup'), findsOneWidget);
    expect(find.text('paste from clipboard'), findsOneWidget);
    expect(find.text('verify & restore'), findsOneWidget);

    // Enter backup payload into TextField
    final textField = find.byType(TextField);
    expect(textField, findsOneWidget);
    await tester.enterText(textField, validBackupJson);
    await tester.pumpAndSettle();

    // Tap verify & restore
    final verifyBtn = find.text('verify & restore');
    await tester.tap(verifyBtn);
    await tester.pump();
    await tester.pump();
    for (int i = 0; i < 50; i++) {
      if (find.text('restore completed').evaluate().isNotEmpty) break;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // Verify completion summary
    expect(find.text('restore completed'), findsOneWidget);
    expect(find.text('summary of restored vault:'), findsOneWidget);
    expect(find.text('done'), findsOneWidget);
    expect(vaultReloaded, isTrue);

    // Tap done
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(find.text('restore completed'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
