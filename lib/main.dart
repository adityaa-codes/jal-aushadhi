import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'core/di/app_dependencies.dart';
import 'data/services/local_db_service.dart';
import 'domain/models/user_settings.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/onboarding/views/onboarding_screen.dart';
import 'ui/features/shell/view_models/vault_lock_view_model.dart';
import 'ui/features/shell/views/main_shell_screen.dart';
import 'ui/features/shell/views/startup_guard_views.dart';
import 'ui/features/shell/views/vault_lock_gate_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    runApp(const WebUnsupportedApp());
    return;
  }

  LocalDbService.ensureDesktopSqliteInitialized();
  final deps = AppDependencies.createDefault();
  final startupWidget = await _bootstrapOrRecover(deps);
  runApp(startupWidget);
}

Future<Widget> _bootstrapOrRecover(AppDependencies deps) async {
  try {
    final app = await _bootstrapVaultApp(deps);
    return app;
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Fatal startup database error: $e');
    }
    return DatabaseRecoveryApp(
      errorMessage: e.toString(),
      onRetry: () => _bootstrapVaultApp(deps),
    );
  }
}

Future<JalAushadhiApp> _bootstrapVaultApp(AppDependencies deps) async {
  await deps.dbService.database;
  final settings = await deps.dbService.getUserSettings();

  try {
    await deps.vibrationService.init();
    await deps.widgetSyncService.init();
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Non-fatal platform service init error: $e');
    }
  }

  deps.vibrationService.isEnabled = settings.hapticsEnabled;
  if (settings.themeMode == 'light') {
    deps.themeController.setMode(ThemeMode.light);
  } else if (settings.themeMode == 'dark') {
    deps.themeController.setMode(ThemeMode.dark);
  } else {
    deps.themeController.setMode(ThemeMode.system);
  }

  unawaited(_scheduleStartupAlarms(deps, settings));
  return JalAushadhiApp(
    hasCompletedOnboarding: settings.hasCompletedOnboarding,
    initialBiometricLockEnabled: settings.biometricLockEnabled,
    dependencies: deps,
  );
}

Future<void> _scheduleStartupAlarms(
  AppDependencies deps,
  UserSettings settings,
) async {
  try {
    await deps.notificationService.init();
    await deps.notificationService.checkAppLaunchNavigation();
    final meds = await deps.dbService.getMedicines();
    await deps.notificationService.syncOnLaunch(
      settings: settings,
      medicines: meds,
    );
    await deps.widgetSyncService.syncWidgets();
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Deferred startup alarm sync error: $e');
    }
  }
}

class JalAushadhiApp extends StatefulWidget {
  final bool hasCompletedOnboarding;
  final bool? initialBiometricLockEnabled;
  final AppDependencies? dependencies;

  const JalAushadhiApp({
    super.key,
    this.hasCompletedOnboarding = true,
    this.initialBiometricLockEnabled,
    this.dependencies,
  });

  @override
  State<JalAushadhiApp> createState() => _JalAushadhiAppState();
}

class _JalAushadhiAppState extends State<JalAushadhiApp>
    with WidgetsBindingObserver {
  late final AppDependencies _deps;
  late final VaultLockViewModel _vaultLockVm;
  late bool _hasCompletedOnboarding;
  bool _didCompleteOnboardingInSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _deps = widget.dependencies ?? AppDependencies.legacyBridge();
    _hasCompletedOnboarding = widget.hasCompletedOnboarding;
    final initialLock = _hasCompletedOnboarding
        ? (widget.initialBiometricLockEnabled ??
            _deps.dbService.cachedSettings?.biometricLockEnabled)
        : false;
    _vaultLockVm = VaultLockViewModel(
      settingsRepo: _deps.settingsRepo,
      biometricService: _deps.biometricService,
      notificationService: _deps.notificationService,
      widgetSyncService: _deps.widgetSyncService,
      isGateActive: _hasCompletedOnboarding,
      initialBiometricLockEnabled: initialLock,
      onVaultReset: _resetToOnboarding,
    );
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vaultLockVm.dispose();
    super.dispose();
  }

  void _completeOnboarding() {
    _didCompleteOnboardingInSession = true;
    _vaultLockVm.setGateActive(true, requireCheck: true);
    setState(() {
      _hasCompletedOnboarding = true;
    });
  }

  void _resetToOnboarding() {
    _deps.themeController.setMode(ThemeMode.system);
    _didCompleteOnboardingInSession = false;
    _vaultLockVm.setGateActive(false);
    setState(() {
      _hasCompletedOnboarding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final platformDisableAnimations =
        View.maybeOf(context)
            ?.platformDispatcher
            .accessibilityFeatures
            .disableAnimations ??
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;

    return ListenableBuilder(
      listenable: _deps.themeController,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'jal aushadhi',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _deps.themeController.themeMode,
          themeAnimationDuration: platformDisableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 280),
          themeAnimationCurve: Curves.easeInOutCubic,
          builder: (context, child) {
            return VaultLockGateView(
              viewModel: _vaultLockVm,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _hasCompletedOnboarding
              ? MainShellScreen(
                  vaultLockVm: _vaultLockVm,
                  renderLockGate: false,
                  initialBiometricLockEnabled: _didCompleteOnboardingInSession
                      ? null
                      : widget.initialBiometricLockEnabled,
                  dependencies: _deps,
                  onVaultWiped: _resetToOnboarding,
                )
              : OnboardingScreen(
                  dependencies: _deps,
                  onComplete: _completeOnboarding,
                ),
        );
      },
    );
  }
}
