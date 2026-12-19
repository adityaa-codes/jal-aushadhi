import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/shell/views/main_shell_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'helpers/test_dependencies.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('MainShellScreen Biometric Vault Gate & Navigation Widget Tests', () {
    testWidgets('biometric gate locks UI on start and only unlocks upon verified biometric scan',
        (WidgetTester tester) async {
      // 1. Setup rejected biometric auth and secure user settings in isolated scope
      final fakeAuth = FakeTestLocalAuthentication(authResult: false);
      final deps = createScopedTestDependencies(auth: fakeAuth);
      final settingsVm = SettingsViewModel(dependencies: deps);
      addTearDown(() async {
        await disposeScopedTestDependencies(deps, tester: tester);
        settingsVm.dispose();
      });

      await tester.runAsync(() async {
        await deps.dbService.database;
        await deps.settingsRepo.saveSettings(
          const UserSettings(biometricLockEnabled: true),
        );
        await settingsVm.loadSettings();
      });

      // 2. Render MainShellScreen with secured settings
      await tester.pumpWidget(
        MaterialApp(
          home: MainShellScreen(settingsVm: settingsVm, dependencies: deps),
        ),
      );
      await tester.pump();

      // 3. Verify security gate is active
      expect(find.text('vault locked'), findsOneWidget);
      expect(find.text('unlock vault'), findsOneWidget);
      expect(find.byIcon(Icons.fingerprint), findsOneWidget);

      // Verify dashboard content is completely hidden behind gate
      expect(find.text('water'), findsNothing);
      expect(find.text('doses'), findsNothing);

      // 4. Tap unlock vault with authResult = false -> remains locked
      await tester.tap(find.text('unlock vault'));
      await tester.pump();
      expect(find.text('vault locked'), findsOneWidget);

      // 5. User provides matching biometric authentication -> unlocks
      fakeAuth.authResult = true;
      await tester.tap(find.text('unlock vault'));
      await tester.pump();
      await pumpUntilCondition(
        tester,
        () => find.text('jal aushadhi').evaluate().isNotEmpty,
      );
      await drainScopedTestAsync(tester);

      // 6. Verify security gate dismissed and shell renders
      expect(find.text('vault locked'), findsNothing);
      expect(find.text('jal aushadhi'), findsOneWidget);
      expect(find.text('today'), findsOneWidget);
      expect(find.text('meds'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('cold start MainShellScreen without preloaded settingsVm fails closed when DB locks vault',
        (WidgetTester tester) async {
      final fakeAuth = FakeTestLocalAuthentication(authResult: false);
      final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_cold_start_');
      final coldDbPath = p.join(tempDir.path, 'cold_start.db');

      final seedDeps = createScopedTestDependencies(
        dbPath: coldDbPath,
        auth: fakeAuth,
      );
      await tester.runAsync(() async {
        final db = await seedDeps.dbService.database;
        await db.update('user_settings', {'biometricLockEnabled': 1}, where: 'id = 1');
        await disposeScopedTestDependencies(seedDeps);
      });

      final coldDeps = createScopedTestDependencies(
        dbPath: coldDbPath,
        auth: fakeAuth,
      );
      addTearDown(() async {
        await disposeScopedTestDependencies(coldDeps);
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      expect(coldDeps.dbService.cachedSettings, isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: MainShellScreen(dependencies: coldDeps),
        ),
      );
      await tester.pump();

      // Frame 0: fail-closed loading gate must never expose dashboard UI before settings load
      expect(find.text('jal aushadhi'), findsNothing);
      expect(find.text('today'), findsNothing);
      expect(find.text('water'), findsNothing);

      // Let postFrameCallback settings load and failed biometric scan finish
      await pumpUntilCondition(
        tester,
        () => find.text('vault locked').evaluate().isNotEmpty,
      );
      await drainScopedTestAsync(tester);

      expect(find.text('vault locked'), findsOneWidget);
      expect(find.text('unlock vault'), findsOneWidget);
      expect(find.text('jal aushadhi'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(coldDeps.dbService.closeDatabase);
    });
  });
}
