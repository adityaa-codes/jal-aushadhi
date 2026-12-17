import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';

class RuntimePlatform {
  RuntimePlatform._();

  @visibleForTesting
  static bool? testEnvironmentOverride;

  static bool get isTestEnvironment {
    if (testEnvironmentOverride != null) return testEnvironmentOverride!;
    return !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  }

  static bool get isDesktop =>
      !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

  static bool get supportsHomeWidgets =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static String get operatingSystemLabel =>
      kIsWeb ? 'Web' : Platform.operatingSystem;
}
