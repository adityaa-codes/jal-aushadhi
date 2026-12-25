import 'dart:io' show File, Platform;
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

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;

  static bool get supportsHomeWidgets => !kIsWeb && Platform.isAndroid;

  static String get operatingSystemLabel =>
      kIsWeb ? 'Web' : Platform.operatingSystem;

  /// Flushes [bytes] to a desktop `file://` destination when returned by a native file picker.
  static Future<void> writeBytesToFileUriIfDesktop(
    Uri uri,
    Uint8List bytes,
  ) async {
    if (!isDesktop || uri.scheme != 'file') return;
    await File.fromUri(uri).writeAsBytes(bytes, flush: true);
  }
}
