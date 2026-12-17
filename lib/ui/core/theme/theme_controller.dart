import 'package:flutter/material.dart';
import '../../../core/platform/runtime_platform.dart';

class ThemeController extends ChangeNotifier {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  bool get isDarkMode {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
  }

  static bool get isRunningInTest {
    if (RuntimePlatform.isTestEnvironment) return true;
    final binding = WidgetsBinding.instance;
    return binding.runtimeType.toString().contains('Test');
  }

  void setMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void toggle([BuildContext? context]) {
    final currentlyDark = context != null
        ? Theme.of(context).brightness == Brightness.dark
        : isDarkMode;
    setMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}

