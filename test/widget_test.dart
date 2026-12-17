import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/shell/views/main_shell_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';

class WidgetTestFakeLocalAuth extends Fake implements LocalAuthentication {
  bool authResult;
  bool deviceSupported;

  WidgetTestFakeLocalAuth({
    this.authResult = false,
    this.deviceSupported = true,
  });

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> get canCheckBiometrics async => true;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const <AuthMessages>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    return authResult;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    AppTypography.useGoogleFonts = false;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
  });

  group('MainShellScreen Biometric Vault Gate & Navigation Widget Tests', () {
    testWidgets('biometric gate locks UI on start and only unlocks upon verified biometric scan',
        (WidgetTester tester) async {
      // 1. Setup rejected biometric auth and secure user settings
      final fakeAuth = WidgetTestFakeLocalAuth(authResult: false);
      BiometricService.instance = BiometricService(auth: fakeAuth);

      final settingsVm = SettingsViewModel();
      await tester.runAsync(() async {
        await LocalDbService.instance.database;
        await LocalDbService.instance.saveUserSettings(
          const UserSettings(biometricLockEnabled: true),
        );
        await settingsVm.loadSettings();
      });

      // 2. Render MainShellScreen with secured settings
      await tester.pumpWidget(
        MaterialApp(
          home: MainShellScreen(settingsVm: settingsVm),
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
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();

      // 6. Verify security gate dismissed and shell renders
      expect(find.text('vault locked'), findsNothing);
      expect(find.text('jal aushadhi'), findsOneWidget);
      expect(find.text('today'), findsOneWidget);
      expect(find.text('meds'), findsOneWidget);

      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => LocalDbService.instance.closeDatabase());
    });

    testWidgets('cold start MainShellScreen without preloaded settingsVm fails closed when DB locks vault',
        (WidgetTester tester) async {
      final fakeAuth = WidgetTestFakeLocalAuth(authResult: false);
      BiometricService.instance = BiometricService(auth: fakeAuth);

      final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_cold_start_');
      final coldDbPath = p.join(tempDir.path, 'cold_start.db');
      addTearDown(() async {
        final existing = await LocalDbService.instance.database;
        await existing.close();
        LocalDbService.instance.resetForTest(customPath: inMemoryDatabasePath);
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      LocalDbService.instance.resetForTest(customPath: coldDbPath);

      // Persist biometricLockEnabled = true to disk DB, then simulate cold start by closing & resetting cache
      await tester.runAsync(() async {
        final db = await LocalDbService.instance.database;
        await db.update('user_settings', {'biometricLockEnabled': 1}, where: 'id = 1');
        await db.close();
      });
      LocalDbService.instance.resetForTest(customPath: coldDbPath);
      expect(LocalDbService.instance.cachedSettings, isNull);

      await tester.pumpWidget(
        const MaterialApp(
          home: MainShellScreen(),
        ),
      );
      await tester.pump();

      // Frame 0: fail-closed loading gate must never expose dashboard UI before settings load
      expect(find.text('jal aushadhi'), findsNothing);
      expect(find.text('today'), findsNothing);
      expect(find.text('water'), findsNothing);

      // Let postFrameCallback settings load and failed biometric scan finish
      for (int i = 0; i < 20; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
        if (find.text('vault locked').evaluate().isNotEmpty) break;
      }

      expect(find.text('vault locked'), findsOneWidget);
      expect(find.text('unlock vault'), findsOneWidget);
      expect(find.text('jal aushadhi'), findsNothing);

      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => LocalDbService.instance.closeDatabase());
    });
  });
}
