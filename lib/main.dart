import 'package:flutter/material.dart';
import 'data/services/local_db_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/vibration_service.dart';
import 'data/services/widget_sync_service.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/theme/theme_controller.dart';
import 'ui/features/onboarding/views/onboarding_screen.dart';
import 'ui/features/shell/views/main_shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // initialize local SQLite database sandbox
  await LocalDbService.instance.database;

  // initialize notification, vibration & home screen widget services
  try {
    await NotificationService.instance.init();
    await VibrationService.instance.init();
    await WidgetSyncService.instance.init();
  } catch (_) {}

  bool hasCompletedOnboarding = false;

  // restore saved settings
  try {
    final settings = await LocalDbService.instance.getUserSettings();
    hasCompletedOnboarding = settings.hasCompletedOnboarding;
    VibrationService.instance.isEnabled = settings.hapticsEnabled;
    if (settings.themeMode == 'light') {
      ThemeController.instance.setMode(ThemeMode.light);
    }

    // Schedule reminders for all active medicines
    final meds = await LocalDbService.instance.getMedicines();
    for (final m in meds.where((m) => m.isActive)) {
      await NotificationService.instance.scheduleMedicineReminder(m);
    }

    // Schedule water cadence reminders
    await NotificationService.instance.scheduleAllWaterCadence(settings);

    // Initial sync of home screen widgets
    await WidgetSyncService.instance.syncWidgets();
  } catch (_) {}

  runApp(JalAushadhiApp(hasCompletedOnboarding: hasCompletedOnboarding));
}

class JalAushadhiApp extends StatefulWidget {
  final bool hasCompletedOnboarding;

  const JalAushadhiApp({
    super.key,
    this.hasCompletedOnboarding = true,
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
          builder: (context, child) {
            return AnimatedTheme(
              data: ThemeController.instance.isDarkMode ? AppTheme.darkTheme : AppTheme.lightTheme,
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeInOutCubic,
              child: child!,
            );
          },
          home: _hasCompletedOnboarding
              ? const MainShellScreen()
              : Builder(
                  builder: (context) => OnboardingScreen(
                    onComplete: () {
                      _completeOnboarding();
                      if (context.mounted && !Navigator.of(context).canPop()) {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(builder: (_) => const MainShellScreen()),
                        );
                      }
                    },
                  ),
                ),
        );
      },
    );
  }
}
