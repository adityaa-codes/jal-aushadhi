import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jal_aushadhi/core/di/app_dependencies.dart';
import 'package:jal_aushadhi/data/services/biometric_service.dart';
import 'package:jal_aushadhi/data/services/partner/partner_http_transport.dart';
import 'package:jal_aushadhi/ui/core/theme/theme_controller.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Deterministic in-memory fake for [LocalAuthentication] across unit and widget tests.
class FakeTestLocalAuthentication extends Fake implements LocalAuthentication {
  bool authResult;
  bool deviceSupported;
  bool checkBiometrics;
  bool throwOnAuth;
  List<BiometricType> biometrics;

  FakeTestLocalAuthentication({
    this.authResult = true,
    this.deviceSupported = true,
    this.checkBiometrics = true,
    this.throwOnAuth = false,
    this.biometrics = const <BiometricType>[BiometricType.fingerprint],
  });

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> get canCheckBiometrics async => checkBiometrics;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => biometrics;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<AuthMessages> authMessages = const <AuthMessages>[],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) async {
    if (throwOnAuth) {
      throw Exception('Biometric sensor error: hardware timeout');
    }
    return authResult;
  }

  @override
  Future<bool> stopAuthentication() async => true;
}

/// Builds a strictly isolated [AppDependencies] graph with fresh SQLite FFI DB,
/// fake biometrics, and an independent [ThemeController].
AppDependencies createScopedTestDependencies({
  String dbPath = inMemoryDatabasePath,
  LocalAuthentication? auth,
  FlutterLocalNotificationsPlugin? notificationsPlugin,
  bool notificationTestOverride = true,
  bool widgetTestOverride = true,
  ThemeController? themeController,
  PartnerHttpTransport? partnerHttpTransport,
}) {
  return AppDependencies.createDefault(
    dbPathOverride: dbPath,
    biometricService: BiometricService(
      auth: auth ?? FakeTestLocalAuthentication(),
    ),
    notificationsPlugin: notificationsPlugin,
    notificationTestOverride: notificationTestOverride,
    widgetTestOverride: widgetTestOverride,
    themeController: themeController ?? ThemeController(),
    partnerHttpTransport: partnerHttpTransport,
  );
}

/// Pumps real FFI / isolate asynchronous work until [predicate] returns true.
Future<void> pumpUntilCondition(
  WidgetTester tester,
  bool Function() predicate, {
  Duration step = const Duration(milliseconds: 20),
  int maxSteps = 100,
}) async {
  for (int i = 0; i < maxSteps; i++) {
    if (predicate()) return;
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump();
  }
}

/// Drains in-flight asynchronous SQLite FFI queries and zone timers inside widget tests.
Future<void> drainScopedTestAsync(
  WidgetTester tester, {
  Duration step = const Duration(milliseconds: 20),
  int steps = 8,
}) async {
  for (int i = 0; i < steps; i++) {
    await tester.runAsync(() => Future<void>.delayed(step));
    await tester.pump();
  }
}

/// Unmounts any active widget tree cleanly, drains in-flight DB queries, closes scoped
/// SQLite DB, and disposes any scoped [ThemeController] created for the test.
Future<void> disposeScopedTestDependencies(
  AppDependencies deps, {
  WidgetTester? tester,
}) async {
  if (tester != null) {
    await drainScopedTestAsync(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await drainScopedTestAsync(tester, steps: 2);
    await tester.runAsync(deps.dbService.closeDatabase);
  } else {
    await deps.dbService.closeDatabase();
  }
  if (!identical(deps.themeController, ThemeController.instance)) {
    deps.themeController.dispose();
  }
}

/// Installs a `SystemChannels.platform` clipboard spy cleaned up in `addTearDown`.
void installMockClipboard(
  WidgetTester tester,
  ValueChanged<String?> onCopied,
) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall methodCall) async {
      if (methodCall.method == 'Clipboard.setData') {
        final args = methodCall.arguments as Map<dynamic, dynamic>?;
        onCopied(args?['text'] as String?);
        return null;
      }
      return null;
    },
  );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });
  }
