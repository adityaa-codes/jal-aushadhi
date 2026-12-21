import 'package:flutter/foundation.dart';

class RuntimePlatform {
  RuntimePlatform._();

  @visibleForTesting
  static bool? testEnvironmentOverride;

  static bool get isTestEnvironment => testEnvironmentOverride ?? false;

  static bool get isDesktop => false;

  static bool get isAndroid => false;

  static bool get supportsHomeWidgets => false;

  static String get operatingSystemLabel => 'Web';

  static Future<void> writeBytesToFileUriIfDesktop(
    Uri uri,
    Uint8List bytes,
  ) async {}
}
