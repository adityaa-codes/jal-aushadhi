import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class ThemeController extends ChangeNotifier {
  ThemeController._() {
    _progress = _themeMode == ThemeMode.dark ? 1.0 : 0.0;
  }
  static final ThemeController instance = ThemeController._();

  ThemeMode _themeMode = ThemeMode.dark;
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  double _progress = 1.0;
  double get progress => _progress;

  AnimationController? _animController;

  static bool get isRunningInTest {
    if (!kIsWeb) {
      try {
        if (Platform.environment.containsKey('FLUTTER_TEST')) return true;
      } catch (_) {}
    }
    final binding = WidgetsBinding.instance;
    return binding.runtimeType.toString().contains('Test');
  }

  void _initControllerIfNeeded() {
    if (_animController != null || isRunningInTest) return;
    try {
      _animController = AnimationController(
        vsync: const _ThemeTickerProvider(),
        duration: const Duration(milliseconds: 320),
        value: _progress,
      )..addListener(() {
        _progress = _animController!.value;
        notifyListeners();
      });
    } catch (_) {}
  }

  void setMode(ThemeMode mode) {
    if (_themeMode == mode && (_progress == (mode == ThemeMode.dark ? 1.0 : 0.0))) return;
    _themeMode = mode;
    final target = mode == ThemeMode.dark ? 1.0 : 0.0;
    _animateTo(target);
  }

  void toggle() {
    final nextMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setMode(nextMode);
  }

  void _animateTo(double target) {
    if (isRunningInTest) {
      _progress = target;
      notifyListeners();
      return;
    }
    _initControllerIfNeeded();
    if (_animController != null) {
      _animController!.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _progress = target;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _animController?.dispose();
    super.dispose();
  }
}

class _ThemeTickerProvider implements TickerProvider {
  const _ThemeTickerProvider();

  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}

