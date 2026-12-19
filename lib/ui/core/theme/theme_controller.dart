import 'package:material_ui/material_ui.dart';
import '../../../core/platform/runtime_platform.dart';

class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  ThemeController() {
    _attachObserver();
  }

  ThemeController._internal() {
    _attachObserver();
  }

  static final ThemeController instance = ThemeController._internal();

  ThemeMode _themeMode = ThemeMode.system;
  bool _observing = false;
  ThemeMode get themeMode => _themeMode;

  bool get isObservingPlatformBrightness => _observing;
  bool get isSystemMode => _themeMode == ThemeMode.system;

  void _attachObserver() {
    try {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    } catch (_) {
      // Pure Dart VM unit test without an initialized WidgetsBinding.
    }
  }

  @override
  void didChangePlatformBrightness() {
    if (_themeMode == ThemeMode.system) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    if (_observing) {
      WidgetsBinding.instance.removeObserver(this);
      _observing = false;
    }
    super.dispose();
  }

  bool get isDarkMode {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
  }

  String get themeModeName => switch (_themeMode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };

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

  /// Applies a persisted `'light'`, `'dark'`, or `'system'` mode name.
  void setModeByName(String modeName) {
    switch (modeName) {
      case 'light':
        setMode(ThemeMode.light);
      case 'dark':
        setMode(ThemeMode.dark);
      case 'system':
        setMode(ThemeMode.system);
    }
  }

  void toggle([BuildContext? context]) {
    final currentlyDark = context != null
        ? Theme.of(context).brightness == Brightness.dark
        : isDarkMode;
    setMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }
}
