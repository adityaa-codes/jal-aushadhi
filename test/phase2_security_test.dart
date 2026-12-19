import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/repositories/medicine_repository.dart';
import 'package:jal_aushadhi/data/repositories/water_repository.dart';
import 'package:jal_aushadhi/data/services/backup_service.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';
import 'package:jal_aushadhi/data/services/hydration_schedule_service.dart';
import 'package:jal_aushadhi/data/services/local_db_service.dart';
import 'package:jal_aushadhi/data/services/notification_service.dart';
import 'package:jal_aushadhi/data/services/vibration_service.dart';
import 'package:jal_aushadhi/data/services/widget_sync_service.dart';
import 'package:jal_aushadhi/domain/models/medicine.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'package:jal_aushadhi/main.dart';
import 'package:jal_aushadhi/ui/core/widgets/compact_switch.dart';
import 'package:jal_aushadhi/ui/features/onboarding/view_models/onboarding_view_model.dart';
import 'package:jal_aushadhi/ui/features/onboarding/views/onboarding_screen.dart';
import 'package:jal_aushadhi/ui/features/settings/view_models/settings_view_model.dart';
import 'package:jal_aushadhi/ui/features/settings/views/dialogs/vault_dialogs.dart';
import 'package:jal_aushadhi/ui/features/settings/views/settings_screen.dart';
import 'package:jal_aushadhi/ui/features/shell/views/main_shell_screen.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _ConfigurableLocalAuth extends Fake implements LocalAuthentication {
  bool deviceSupported;
  bool canCheck;
  bool authResult;
  bool hangAuthenticate;
  int stopCallCount = 0;
  int authenticateCallCount = 0;
  Completer<void>? stopCompleter;

  _ConfigurableLocalAuth({
    this.deviceSupported = true,
    this.canCheck = true,
    this.authResult = true,
    this.hangAuthenticate = false,
  });

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> get canCheckBiometrics async => canCheck;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const <AuthMessages>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) {
    authenticateCallCount++;
    if (hangAuthenticate) {
      return Completer<bool>().future;
    }
    return Future<bool>.value(authResult);
  }

  @override
  Future<bool> stopAuthentication() async {
    stopCallCount++;
    if (stopCompleter != null) {
      await stopCompleter!.future;
    }
    return true;
  }
}

class _TrackingMedicineRepo extends MedicineRepository {
  int getMedicinesCalls = 0;

  _TrackingMedicineRepo({
    required super.dbService,
    required super.notificationService,
    required super.widgetSyncService,
  });

  @override
  Future<List<Medicine>> getMedicines() {
    getMedicinesCalls++;
    return super.getMedicines();
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() predicate, {
  int maxTries = 40,
}) async {
  for (int i = 0; i < maxTries; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    if (predicate()) return;
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 2 Security & Vault Hardening', () {
    testWidgets(
      'locked lifecycle hides pushed ActivityLogScreen and replay OnboardingScreen and defers reload until unlock',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final fakeAuth = _ConfigurableLocalAuth(authResult: true);
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => db.closeDatabase());

        final biometrics = BiometricService(auth: fakeAuth);
        final scheduleService = HydrationScheduleService();
        final vibrationService = VibrationService();
        final waterRepo = WaterRepository(dbService: db);
        final widgetSync = WidgetSyncService(
          dbService: db,
          scheduleService: scheduleService,
          isTestOverride: true,
        );
        final notifications = NotificationService(
          dbService: db,
          scheduleService: scheduleService,
          vibrationService: vibrationService,
          widgetSyncService: widgetSync,
          waterRepo: waterRepo,
          isTestOverride: true,
        );
        final trackingMedRepo = _TrackingMedicineRepo(
          dbService: db,
          notificationService: notifications,
          widgetSyncService: widgetSync,
        );
        final deps = AppDependencies.createDefault(
          dbService: db,
          scheduleService: scheduleService,
          vibrationService: vibrationService,
          biometricService: biometrics,
          widgetSyncService: widgetSync,
          notificationService: notifications,
          waterRepo: waterRepo,
          medicineRepo: trackingMedRepo,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );

        await tester.runAsync(() async {
          await db.database;
          await db.saveUserSettings(
            const UserSettings(
              biometricLockEnabled: true,
              hasCompletedOnboarding: true,
            ),
          );
          await db.insertMedicine(
            Medicine(
              id: 'med_lock_test',
              name: 'Metformin',
              dosage: '500',
              unit: 'mg',
              scheduledTime: '08:00',
              createdAt: DateTime(2026, 1, 1),
            ),
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            home: MainShellScreen(dependencies: deps),
          ),
        );
        await tester.pump();

        // Fail closed while initially locked; unlock vault first.
        expect(find.text('vault locked'), findsOneWidget);
        expect(find.text('Metformin'), findsNothing);
        await tester.tap(find.text('unlock vault'));
        await _pumpUntil(tester, () => find.bySemanticsLabel('Open full intake log').evaluate().isNotEmpty);
        expect(find.text('vault locked'), findsNothing);

        // Push ActivityLogScreen onto nested Navigator.
        await tester.ensureVisible(find.bySemanticsLabel('Open full intake log'));
        await tester.tap(find.bySemanticsLabel('Open full intake log'));
        await _pumpUntil(tester, () => find.text('intake log').evaluate().isNotEmpty);
        expect(find.text('intake log'), findsOneWidget);

        // Pause -> lock immediately hides ActivityLogScreen (both visibility and hit-testability).
        fakeAuth.authResult = false;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();

        expect(find.text('vault locked'), findsOneWidget);
        expect(find.text('intake log'), findsNothing);
        expect(find.text('intake log').hitTestable(), findsNothing);

        // Resuming while locked must NOT reload medicines before biometric unlock succeeds.
        final callsBeforeResume = trackingMedRepo.getMedicinesCalls;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await _pumpUntil(tester, () => fakeAuth.authenticateCallCount >= 2);
        expect(trackingMedRepo.getMedicinesCalls, equals(callsBeforeResume));
        expect(find.text('intake log'), findsNothing);

        // Authenticate successfully -> ActivityLogScreen state restored & data reloads.
        fakeAuth.authResult = true;
        await tester.tap(find.text('unlock vault'));
        await _pumpUntil(tester, () => find.text('intake log').evaluate().isNotEmpty);
        expect(trackingMedRepo.getMedicinesCalls, greaterThan(callsBeforeResume));

        // Pop back to shell, switch to Settings -> push replay OnboardingScreen, then pause & verify locked.
        await tester.tap(find.byTooltip('Back'));
        await _pumpUntil(tester, () => find.text('settings').evaluate().isNotEmpty);
        await tester.tap(find.text('settings'));
        await _pumpUntil(tester, () => find.text('replay onboarding walkthrough').evaluate().isNotEmpty);
        await tester.ensureVisible(find.text('replay onboarding walkthrough'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('replay onboarding walkthrough'));
        await _pumpUntil(tester, () => find.text('jal aushadhi · clinical vault').evaluate().isNotEmpty);
        expect(find.text('jal aushadhi · clinical vault'), findsOneWidget);

        fakeAuth.authResult = false;
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();

        expect(find.text('vault locked'), findsOneWidget);
        expect(find.text('jal aushadhi · clinical vault'), findsNothing);
        expect(find.text('jal aushadhi · clinical vault').hitTestable(), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      },
    );

    testWidgets(
      'unloaded SettingsViewModel and onboarding-with-biometrics transition both fail closed on frame 0',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        // Case A: MainShellScreen injected with unloaded SettingsViewModel against secured DB.
        final fakeAuthA = _ConfigurableLocalAuth(authResult: false);
        final dbA = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => dbA.closeDatabase());
        await tester.runAsync(() async {
          await dbA.database;
          await dbA.saveUserSettings(const UserSettings(biometricLockEnabled: true));
        });
        final depsA = AppDependencies.createDefault(
          dbService: dbA,
          biometricService: BiometricService(auth: fakeAuthA),
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        final unloadedSettingsVm = SettingsViewModel(dependencies: depsA);
        expect(unloadedSettingsVm.hasLoaded, isFalse);

        await tester.pumpWidget(
          MaterialApp(
            home: MainShellScreen(
              settingsVm: unloadedSettingsVm,
              dependencies: depsA,
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('today'), findsNothing);
        expect(find.text('meds'), findsNothing);
        expect(find.text('jal aushadhi'), findsNothing);

        await _pumpUntil(tester, () => find.text('vault locked').evaluate().isNotEmpty);
        expect(find.text('vault locked'), findsOneWidget);
        expect(find.text('today'), findsNothing);

        // Case B: JalAushadhiApp transition onboarding (with biometrics enabled) -> finish fails closed.
        final fakeAuthB = _ConfigurableLocalAuth(authResult: true);
        final dbB = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        addTearDown(() => dbB.closeDatabase());
        await tester.runAsync(() async {
          await dbB.database;
        });
        final depsB = AppDependencies.createDefault(
          dbService: dbB,
          biometricService: BiometricService(auth: fakeAuthB),
          notificationTestOverride: true,
          widgetTestOverride: true,
        );

        await tester.pumpWidget(
          JalAushadhiApp(
            hasCompletedOnboarding: false,
            initialBiometricLockEnabled: false,
            dependencies: depsB,
          ),
        );
        await tester.pumpAndSettle();

        // Advance from Step 0 -> Step 3.
        await tester.tap(find.text('next: hydration baseline →'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('next: daily routine →'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('next: system readiness →'));
        await tester.pumpAndSettle();

        // Enable biometric vault lock in Step 3 (succeeds via fakeAuthB.authResult = true).
        final bioSwitch = find.byType(CompactSwitch);
        expect(bioSwitch, findsOneWidget);
        await tester.ensureVisible(bioSwitch);
        await tester.tap(bioSwitch);
        await _pumpUntil(tester, () => fakeAuthB.authenticateCallCount >= 1);

        // Advance to Step 4 and deny subsequent auth so post-onboarding gate locks.
        await tester.tap(find.text('next: first medicine →'));
        await tester.pumpAndSettle();
        fakeAuthB.authResult = false;

        await tester.tap(find.text('initialize vault & enter →'));
        await tester.pump();
        await tester.pump();

        // Frame 0 of MainShellScreen must never expose DashboardScreen tabs!
        expect(find.text('today'), findsNothing);
        expect(find.text('meds'), findsNothing);

        await _pumpUntil(tester, () => find.text('vault locked').evaluate().isNotEmpty);
        expect(find.text('vault locked'), findsOneWidget);
        expect(find.text('today'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      },
    );

    test(
      'BiometricService timeout resets in-flight guard and serializes stopAuthentication',
      () async {
        final stopGate = Completer<void>();
        final hangingAuth = _ConfigurableLocalAuth(hangAuthenticate: true)
          ..stopCompleter = stopGate;
        final service = BiometricService(
          auth: hangingAuth,
          authTimeout: const Duration(milliseconds: 120),
        );

        final authFuture = service.authenticateWithStatus();
        expect(service.isAuthenticating, isTrue);

        // Concurrent callers see inProgress; stopAuthentication deduplicates in-flight stop.
        final concurrent = await service.authenticateWithStatus();
        expect(concurrent.status, equals(BiometricAuthStatus.inProgress));

        final stop1 = service.stopAuthentication();
        final stop2 = service.stopAuthentication();
        stopGate.complete();
        await Future.wait([stop1, stop2]);
        expect(hangingAuth.stopCallCount, equals(1));
        expect(service.isAuthenticating, isFalse);

        // Allow timed-out prompt to finish and verify in-flight guard resets cleanly.
        hangingAuth.stopCompleter = null;
        final timedOut = await authFuture;
        expect(timedOut.status, equals(BiometricAuthStatus.timedOut));
        expect(service.isAuthenticating, isFalse);
        expect(hangingAuth.stopCallCount, equals(2));
      },
    );

    testWidgets(
      'unavailable biometrics blocks Step 3 toggle and VaultLockGateView recovers cleanly via resetLocalVault',
      (WidgetTester tester) async {
        final unavailableAuth = _ConfigurableLocalAuth(
          deviceSupported: false,
          canCheck: false,
          authResult: false,
        );
        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        final deps = AppDependencies.createDefault(
          dbService: db,
          biometricService: BiometricService(auth: unavailableAuth),
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        final onboardingVm = OnboardingViewModel(
          dependencies: deps,
          initialStep: 3,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: OnboardingScreen(dependencies: deps, viewModel: onboardingVm),
          ),
        );
        await tester.pumpAndSettle();

        final bioSwitch = find.byType(CompactSwitch);
        expect(bioSwitch, findsOneWidget);
        await tester.ensureVisible(bioSwitch);
        await tester.tap(bioSwitch);
        await _pumpUntil(tester, () => onboardingVm.biometricLockError != null);
        expect(onboardingVm.settings.biometricLockEnabled, isFalse);
        expect(
          find.textContaining('no biometric or device lock is configured'),
          findsWidgets,
        );

        // VaultLockGateView recovery & double-confirmed resetLocalVault.
        await tester.runAsync(() async {
          await db.database;
          await db.saveUserSettings(
            const UserSettings(
              biometricLockEnabled: true,
              hasCompletedOnboarding: true,
            ),
          );
          await db.insertMedicine(
            Medicine(
              id: 'med_recover',
              name: 'Aspirin',
              dosage: '75',
              unit: 'mg',
              scheduledTime: '09:00',
              createdAt: DateTime(2026, 1, 1),
            ),
          );
        });

        bool vaultWiped = false;
        await tester.pumpWidget(
          MaterialApp(
            home: MainShellScreen(
              dependencies: deps,
              onVaultWiped: () => vaultWiped = true,
            ),
          ),
        );
        await _pumpUntil(tester, () => find.text('reset local vault').evaluate().isNotEmpty);

        expect(find.text('reset local vault'), findsOneWidget);
        await tester.ensureVisible(find.text('reset local vault'));
        await tester.tap(find.text('reset local vault'));
        await tester.pump();

        expect(find.text('confirm reset vault'), findsOneWidget);
        await tester.ensureVisible(find.text('confirm reset vault'));
        await tester.tap(find.text('confirm reset vault'));
        await _pumpUntil(tester, () => vaultWiped);

        expect(vaultWiped, isTrue);
        await tester.runAsync(() async {
          expect(await db.getMedicines(), isEmpty);
          final resetSettings = await db.getUserSettings();
          expect(resetSettings.biometricLockEnabled, isFalse);
          expect(resetSettings.hasCompletedOnboarding, isFalse);
        });

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await db.closeDatabase();
        });
      },
    );

    testWidgets(
      'BackupService validates payload structure, handles CRLF checksums, desktop file write flushes UTF-8, and export avoids auto-clipboard',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final db = LocalDbService(dbPathOverride: inMemoryDatabasePath);
        late int expectedMedCount;
        await tester.runAsync(() async {
          await db.database;
          await db.insertMedicine(
            Medicine(
              id: 'med_backup',
              name: 'Vitamin D3',
              dosage: '1000',
              unit: 'IU',
              scheduledTime: '08:30',
              createdAt: DateTime(2026, 1, 1),
            ),
          );
          expectedMedCount = (await db.getMedicines()).length;
        });

        final backup = BackupService(dbService: db);

        // 1. Structural error on {'medicines': {}} returns descriptive error, never 'json syntax error'.
        const invalidPayload = '{"medicines": {}}';
        final invalidChecksum = sha256.convert(utf8.encode(invalidPayload)).toString();
        final malformedEnvelope = json.encode({
          'schema': BackupService.currentSchema,
          'checksum': invalidChecksum,
          'payload': invalidPayload,
        });
        await tester.runAsync(() async {
          final badResult = await backup.restoreVault(malformedEnvelope);
          expect(badResult.success, isFalse);
          expect(badResult.message, contains("'medicines' must be a list of objects"));
          expect(badResult.message, isNot(contains('json syntax error')));
        });

        // 2. CRLF-normalized payload envelope restores cleanly.
        await tester.runAsync(() async {
          final exported = await backup.exportVaultWithDetails();
          final envelope = json.decode(exported.jsonString) as Map<String, dynamic>;
          final lfRaw = envelope['payload'] as String;
          final crlfRaw = lfRaw.replaceAll('\n', '\r\n');
          final crlfEnvelope = json.encode({
            'schema': BackupService.currentSchema,
            'checksum': exported.checksum,
            'payload': crlfRaw,
          });
          final okResult = await backup.restoreVault(crlfEnvelope);
          expect(okResult.success, isTrue);
          expect(okResult.medicineCount, equals(expectedMedCount));
          final restoredMeds = await db.getMedicines();
          expect(restoredMeds.any((m) => m.id == 'med_backup'), isTrue);
        });

        // 3. Desktop saveVaultBackupFile writes exact UTF-8 bytes to file:// destination.
        final tempDir = Directory.systemTemp.createTempSync('jal_aushadhi_export_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });
        await tester.runAsync(() async {
          final exportDetails = await backup.exportVaultWithDetails();
          final targetFile = File(p.join(tempDir.path, exportDetails.fileName));
          final savedUri = await saveVaultBackupFile(
            exportDetails,
            pickSaveUri: ({
              required String fileName,
              required Uint8List bytes,
              required String mimeType,
              required String dialogTitle,
            }) async {
              return Uri.file(targetFile.path);
            },
          );
          expect(savedUri, isNotNull);
          expect(targetFile.existsSync(), isTrue);
          expect(await targetFile.readAsString(), equals(exportDetails.jsonString));
        });

        // 4. Settings export does NOT automatically copy plaintext JSON to clipboard,
        // and explicit copy handles platform exceptions gracefully.
        int clipboardSetCalls = 0;
        String? lastCopied;
        bool failClipboard = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardSetCalls++;
            if (failClipboard) {
              throw PlatformException(code: 'CLIPBOARD_ERR', message: 'denied');
            }
            lastCopied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final deps = AppDependencies.createDefault(
          dbService: db,
          backupService: backup,
          notificationTestOverride: true,
          widgetTestOverride: true,
        );
        final settingsVm = SettingsViewModel(dependencies: deps);
        await tester.runAsync(() => settingsVm.loadSettings());

        await tester.pumpWidget(
          MaterialApp(
            home: SettingsScreen(viewModel: settingsVm, dependencies: deps),
          ),
        );
        await tester.pumpAndSettle();

        final exportBtn = find.text('export');
        await tester.scrollUntilVisible(
          exportBtn,
          300,
          scrollable: find.byType(Scrollable),
        );
        await tester.pumpAndSettle();
        await tester.tap(exportBtn);
        await _pumpUntil(
          tester,
          () => find.text('vault backup exported').evaluate().isNotEmpty,
        );

        // Zero auto-clipboard writes on export!
        expect(clipboardSetCalls, equals(0));
        expect(lastCopied, isNull);

        // Explicit user-triggered copy plaintext still works and catches failures cleanly.
        await tester.tap(find.text('copy plaintext'));
        await tester.pump();
        expect(clipboardSetCalls, equals(1));
        expect(lastCopied, contains(BackupService.currentSchema));

        failClipboard = true;
        await tester.tap(find.text('copy plaintext'));
        await tester.pumpAndSettle();
        expect(find.textContaining('clipboard error'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await db.closeDatabase();
        });
      },
    );
  });
}
