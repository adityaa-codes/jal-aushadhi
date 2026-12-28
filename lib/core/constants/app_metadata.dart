/// Canonical application version and maintainer metadata aligned with `pubspec.yaml`.
class AppMetadata {
  const AppMetadata._();

  /// Display name matching `pubspec.yaml` and launcher labels.
  static const String appName = 'jal aushadhi';

  /// Primary open-source maintainer name.
  static const String maintainerName = 'Aditya Gupta';

  /// Maintainer support email for user bug reports and compliance contact.
  static const String supportEmail = 'adityaa.developer@gmail.com';

  /// Canonical GitHub repository path.
  static const String githubUrl = 'github.com/adityaa-codes/jal-aushadhi';

  /// Public privacy policy URL hosted on Cloudflare Pages.
  static const String privacyPolicyUrl = 'https://jal-aushadhi.pages.dev/privacy';

  /// Semantic version matching the `version:` prefix in `pubspec.yaml`.
  static const String version = '2.1.1';

  /// Build number matching the `+` suffix in `pubspec.yaml`.
  static const String buildNumber = '7';

  /// Full version string with build number for About & diagnostics views.
  static const String versionWithBuild = '$version (build $buildNumber)';

  /// Badge label shown in Settings About section.
  static const String versionLabel = 'v$version (build $buildNumber)';

  /// Compile-time flag set with `--dart-define=OFFLINE_ONLY=true` for FOSS/F-Droid builds.
  static const bool isOfflineOnly =
      bool.fromEnvironment('OFFLINE_ONLY', defaultValue: false);
}
