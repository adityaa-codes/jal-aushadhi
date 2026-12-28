# Jal Aushadhi

A calm, local-first medicine adherence and hydration tracker built with Flutter.

By default, there are no accounts, no telemetry, and no cloud sync: medicine schedules, dose logs, hydration records, and preferences stay on your phone inside a local SQLite database (`jal_aushadhi.db`). An optional, opt-in Partner Mode is available when you want to share routines and alerts with a trusted person.

- Landing page: <https://jal-aushadhi.pages.dev>
- Privacy policy: <https://jal-aushadhi.pages.dev/privacy>
- Security policy: [SECURITY.md](SECURITY.md)

## Install on Android

- **GitHub Releases (full build, optional Partner Mode)**: download the signed APK matching your CPU (`arm64-v8a` for modern phones) from [Releases](https://github.com/adityaa-codes/jal-aushadhi/releases).
- **Obtainium (auto-updates from GitHub Releases)**: [add to Obtainium](https://apps.obtainium.imranr.dev/redirect.html?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522com.jalaushadhi.jal_aushadhi%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252Fadityaa-codes%252Fjal-aushadhi%2522%252C%2522author%2522%253A%2522adityaa-codes%2522%252C%2522name%2522%253A%2522jal%2520aushadhi%2522%252C%2522additionalSettings%2522%253A%2522%257B%255C%2522apkFilterRegEx%255C%2522%253A%255C%2522arm64-v8a%255C%255C%255C%255C.apk%2524%255C%2522%252C%255C%2522fallbackToOlderReleases%255C%2522%253Atrue%257D%2522%257D), or import [docs/obtainium/jal-aushadhi.json](docs/obtainium/jal-aushadhi.json). The preset tracks `arm64-v8a.apk`; clear `apkFilterRegEx` if you need `armeabi-v7a` or `x86_64`.
- **Self-hosted F-Droid repository (offline-only, zero Firebase, zero `INTERNET`)**: published automatically on GitHub Pages by [fdroid-repo.yml](.github/workflows/fdroid-repo.yml) at `https://adityaa-codes.github.io/jal-aushadhi/fdroid/repo` (enable once under **Settings -> Pages -> Source: GitHub Actions**, then visit `https://adityaa-codes.github.io/jal-aushadhi/` for the fingerprint and `fdroidrepos://` link). Because offline and full APKs share the same signing key, you can switch cleanly between them.

## Screenshots

Rendered directly from the Flutter widget tree in dark mode using `DemoVaultSeeder` sample data (run `flutter test tool/render_site_screenshots.dart` to regenerate). Partner Mode stays offline until you opt in.

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/today.png" alt="Today dashboard" width="240" /><br /><sub><strong>today dashboard</strong></sub></td>
    <td align="center"><img src="docs/screenshots/meds.png" alt="Medicine locker" width="240" /><br /><sub><strong>medicine locker</strong></sub></td>
    <td align="center"><img src="docs/screenshots/water.png" alt="Hydration hub" width="240" /><br /><sub><strong>hydration hub</strong></sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/settings.png" alt="Settings and body metrics" width="240" /><br /><sub><strong>settings &amp; metrics</strong></sub></td>
    <td align="center"><img src="docs/screenshots/partner-hub.png" alt="Partner Mode hub offline by default" width="240" /><br /><sub><strong>partner mode (offline default)</strong></sub></td>
    <td align="center"><img src="docs/screenshots/partner-auth.png" alt="Partner Mode sign-in and recovery" width="240" /><br /><sub><strong>partner sign-in &amp; recovery</strong></sub></td>
  </tr>
</table>

## Features

- **Medicine locker**: Dosing schedules tied to meal windows, multiple formats (pill, capsule, drops), stock tracking with low-stock threshold alerts, critical-medicine flags, and dose state logging (taken, snooze, skip, undo).
- **Hydration hub**: Daily target calculated from body weight, calorie target, and activity level (rounded to 50 ml) or set via custom override, circadian water schedule respecting pre- and post-meal pause buffers, one-tap logging, and a 7-day trend chart.
- **Local reminders and widgets**: Six Android notification channels covering standard, critical, silent, silent-critical, refill, and vault alerts, repeatable snooze actions, boot-time rescheduling, and native Kotlin Android home-screen AppWidgets (`WaterWidgetProvider`, `ScheduleWidgetProvider`, `MidnightWidgetRolloverReceiver`).
- **Vault ownership**: Optional OS biometric gate (`VaultLockGateView`), plaintext JSON backup/restore (`jal_aushadhi_integrity_v1`) paired with `SHA-256` integrity checksums, and a full data wipe option.
- **Clinical summary**: One-page offline PDF summary (`jal_aushadhi_clinical_summary`) generated locally via `pdf` and `printing`.
- **Accessible interface**: Bundled `SpaceMono` typography, WCAG AA contrast across light and dark themes, keyboard focus traversal, reduced-motion support, and interactive onboarding.

## Tech stack

- **Flutter** 3.50.1 (`stable`) / **Dart** 3.14.0
- **Storage**: `sqflite` on mobile, `sqflite_common_ffi` on desktop
- **Architecture**: Modular MVVM with `ChangeNotifier` view models, use cases, DAOs, and explicit dependency injection (`AppDependencies`)
- **Packages**: `flutter_local_notifications`, `flutter_timezone`, `timezone`, `local_auth`, `home_widget`, `pdf`, `printing`, `file_picker`, `crypto`, `vibration`, `path_provider`, `path`, `intl`, `uuid`, `material_ui`, `cupertino_icons`
- **Static site**: `deploy/cloudflare-pages` (pure semantic HTML, modular CSS, external JS, self-hosted `SpaceMono` fonts, strict CSP headers, and `_redirects` deployed via Cloudflare Pages)

## Project structure

```text
lib/
  core/constants/         AppMetadata (version, URLs, maintainer contact)
  core/di/                AppDependencies composition root
  core/platform/          Runtime platform abstraction (mobile, desktop, web)
  domain/models/          Medicine, DoseLog, WaterLog, UserSettings, ClockTime, bounds
  domain/use_cases/       LogDose, UndoDose, ManageMedicine, LogWater, UpdateSettings
  domain/utils/           AdherenceCalculator and calendar date helpers
  data/repositories/      Medicine, water, and settings repositories
  data/services/          Notification, hydration schedule, backup, PDF, biometric, haptic, widget sync facades
  data/services/db/       SQLite connection manager, schema migrator, DAOs, demo seeder
  ui/core/                Theme tokens, bundled typography controller, accessible shared widgets
  ui/features/            Feature view models, views, widgets, and dialogs (dashboard, medicine, water, settings, onboarding, shell)
android/                  Android runner and Kotlin home-screen AppWidgets
ios/ linux/ macos/ web/ windows/   Flutter platform scaffolds
deploy/cloudflare-pages/  Landing page, /privacy page, styles.css, app.js, _headers, _redirects, fonts
scripts/                  App icon generator and site/metadata verification check
tool/                     Local render capture helpers
test/                     Unit, security, scheduling, accessibility, and widget tests
```

## Getting started

Requires Flutter 3.50.1 (`stable`) or newer with Dart 3.14.0+.

```bash
flutter pub get
flutter run
```

### Platforms

- **Android** is the primary target. Native home-screen widgets live in `android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/`.
- **Linux desktop** builds via `sqflite_common_ffi` (`libsqlite3-dev` required).
- **iOS, macOS, and Windows** include standard Flutter scaffolds, though mobile-only plugins (exact alarms, biometrics, AppWidgets) behave differently across platforms.
- **Web** displays a startup unsupported guard because local SQLite vault storage is not available in browsers.

### Build

Production Android releases require a signing keystore configured in `android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Release tasks fail closed when `android/key.properties` is missing unless verification fallback is enabled explicitly:

```bash
# Signed production release (requires android/key.properties)
flutter build apk --release --split-per-abi
flutter build appbundle --release

# Local debug-signed verification build only
flutter build apk --release -PallowDebugReleaseSigning=true
```

### Static site (`deploy/cloudflare-pages`)

```bash
python3 scripts/verify_site.py
npx wrangler pages deploy deploy/cloudflare-pages --project-name jal-aushadhi
```

## Testing

```bash
flutter analyze --fatal-infos --fatal-warnings
flutter test
python3 scripts/verify_site.py
```

All tests run against scoped in-memory SQLite instances via `sqflite_common_ffi` and fake platform adapters cleanly with zero host data writes. On Linux, install `libsqlite3-dev` so the SQLite dynamic library resolves. Render helpers in `tool/` write sample PNG screenshots only to the OS temp directory.

## Medical disclaimer

Jal Aushadhi is an offline adherence companion and personal logging tool. It does not provide medical diagnoses, treatment, or prescriptions. Do not use it in medical emergencies (call `112`, `911`, `999`, `102`, or `108` immediately), and do not rely on software alarms alone for life-critical medications. Always follow your physician's or pharmacist's instructions. See the full disclaimer in app under **Settings -> medical & regulatory disclaimer**.

## Contributing

Issues and pull requests are welcome. Before opening a PR, run `flutter analyze --fatal-infos --fatal-warnings`, `flutter test`, and `python3 scripts/verify_site.py`. See [SECURITY.md](SECURITY.md) for reporting vulnerabilities privately.

## License

[MIT](LICENSE) copyright Aditya Gupta
