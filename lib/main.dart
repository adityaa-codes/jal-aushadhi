import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/di/app_dependencies.dart';
import 'data/services/local_db_service.dart';
import 'domain/models/user_settings.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/theme/theme_controller.dart';
import 'ui/features/onboarding/views/onboarding_screen.dart';
import 'ui/features/shell/views/main_shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  LocalDbService.ensureDesktopSqliteInitialized();

  final deps = AppDependencies.createDefault();

  // initialize local SQLite database sandbox
  await deps.dbService.database;

  // initialize vibration & home screen widget services quickly
  try {
    await deps.vibrationService.init();
    await deps.widgetSyncService.init();
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Service init error: $e');
    }
  }

  bool hasCompletedOnboarding = false;
  bool biometricLockEnabled = false;
  UserSettings settings = const UserSettings();

  // restore saved settings
  try {
    settings = await deps.dbService.getUserSettings();
    hasCompletedOnboarding = settings.hasCompletedOnboarding;
    biometricLockEnabled = settings.biometricLockEnabled;
    deps.vibrationService.isEnabled = settings.hapticsEnabled;
    if (settings.themeMode == 'light') {
      ThemeController.instance.setMode(ThemeMode.light);
    } else if (settings.themeMode == 'dark') {
      ThemeController.instance.setMode(ThemeMode.dark);
    } else {
      ThemeController.instance.setMode(ThemeMode.system);
    }
  } catch (e) {
    if (kDebugMode) {
      debugPrint('Startup settings error: $e');
    }
  }

  runApp(JalAushadhiApp(
    hasCompletedOnboarding: hasCompletedOnboarding,
    initialBiometricLockEnabled: biometricLockEnabled,
    dependencies: deps,
  ));

  // Defer alarm rescheduling and widget sync off the first-frame startup path.
  unawaited(_scheduleStartupAlarms(deps, settings));
}

Future<void> _scheduleStartupAlarms(AppDependencies deps, UserSettings settings) async {
  try {
    await deps.notificationService.init();
    if (settings.autoRescheduleOnBoot) {
      final meds = await deps.dbService.getMedicines();
      await deps.notificationService.rescheduleAll(
        settings: settings,
        medicines: meds,
      );
    }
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

class _JalAushadhiAppState extends State<JalAushadhiApp> {
  late bool _hasCompletedOnboarding;

  @override
  void initState() {
    super.initState();
    _hasCompletedOnboarding = widget.hasCompletedOnboarding;
  }

  void _completeOnboarding() {
    setState(() {
      _hasCompletedOnboarding = true;
    });
  }

  void _resetToOnboarding() {
    ThemeController.instance.setMode(ThemeMode.dark);
    setState(() {
      _hasCompletedOnboarding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'jal aushadhi',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeController.instance.themeMode,
          themeAnimationDuration: const Duration(milliseconds: 280),
          themeAnimationCurve: Curves.easeInOutCubic,
          home: _hasCompletedOnboarding
              ? MainShellScreen(
                  initialBiometricLockEnabled: widget.initialBiometricLockEnabled,
                  dependencies: widget.dependencies,
                  onVaultWiped: _resetToOnboarding,
                )
              : OnboardingScreen(
                  dependencies: widget.dependencies,
                  onComplete: _completeOnboarding,
                ),
        );
      },
    );
  }
}
