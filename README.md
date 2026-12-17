# Jal Aushadhi

A calm, local-first medicine adherence and hydration tracker built with Flutter.

No accounts, no telemetry, no backend. Your medicine locker, dose history, and hydration logs live in an on-device SQLite database.

- Landing page: <https://jal-aushadhi.pages.dev>
- Privacy policy: <https://privacy-jal-aushadhi.pages.dev>

## Features

- **Medicine locker** — dosing schedules mapped to meal windows, multiple formats (pill, capsule, drops), stock counts with refill warnings, critical-medicine flags, and a full dose log (taken / snoozed / skipped).
- **Hydration hub** — daily target based on body weight, calorie target, and activity level; circadian watering schedule with pre- and post-meal pause buffers; one-tap volume logging; 7-day intake trend.
- **Reminders** — local notifications for doses and hydration slots, repeatable snooze, reschedule-all, and boot-time rescheduling. Android home-screen widgets for water and daily schedule.
- **Privacy & ownership** — optional biometric vault lock, JSON backup and restore with SHA-256 integrity verification, and a clear-all-data wipe.
- **Clinical summary** — one-page PDF adherence report for physician consultations.
- **Interface** — lowercase monospace aesthetic, light and dark themes, onboarding flow, and offline privacy/medical-disclaimer disclosures.

## Tech stack

- **Flutter** 3.47.7 (stable) / **Dart** 3.13.5
- **Storage:** `sqflite` on mobile, `sqflite_common_ffi` on desktop
- **State:** `ChangeNotifier` view models per feature
- **Packages:** `flutter_local_notifications`, `local_auth`, `home_widget`, `pdf` + `printing`, `shared_preferences`, `google_fonts`, `vibration`, `timezone`
- **Static site:** `deploy/cloudflare-pages` (plain HTML, deployed with Wrangler)

## Project structure

```text
lib/
  domain/models/          Medicine, DoseLog, WaterLog, UserSettings
  data/services/          SQLite, notifications, backup, PDF, biometrics, widgets, hydration schedule
  data/repositories/      Medicine, water, and settings repositories
  ui/core/                Theme tokens, typography, shared widgets
  ui/features/            Dashboard, medicine, water, settings, onboarding, shell
android/                  Android runner + native home-screen widget providers
ios/ linux/ macos/ web/ windows/   Flutter platform scaffolds
deploy/cloudflare-pages/  Landing page and privacy policy
scripts/                  App icon generator
test/                     Unit, widget, and render tests
```

## Getting started

Requires Flutter 3.47.7 (stable) or newer with Dart 3.13+.

```bash
flutter pub get
flutter run
```

### Platforms

- **Android** is the primary target. Native home-screen widgets live in `android/app/src/main/kotlin/com/jalaushadhi/jal_aushadhi/`.
- **Desktop (Linux)** builds through `sqflite_common_ffi`.
- **iOS, macOS, Windows, and web** have standard Flutter scaffolds. Mobile-only plugins (notifications, biometrics, widgets) behave differently there, and web does not provide the SQLite runtime used by the app.

### Build

```bash
flutter build apk --release
```

Release builds currently use the debug signing config from the Flutter template; configure your own keystore before distributing.

### Landing page

```bash
npx wrangler pages deploy deploy/cloudflare-pages --project-name jal-aushadhi
```

## Testing

```bash
flutter analyze
flutter test
```

The suite covers database behavior, scheduling, view models, UI flows, notifications, backup/restore, and render checks. Tests use an in-memory SQLite database through `sqflite_common_ffi`; on Linux, install `libsqlite3-0` (or `libsqlite3-dev`) if the FFI library is missing.

Render tests write screenshots to the system temp directory and never touch app data.

## Medical disclaimer

Jal Aushadhi is an offline adherence companion and personal logging tool. It does not provide medical diagnoses, treatment, or prescriptions. Do not use it in medical emergencies, and do not rely on it solely for life-critical medications. Always follow your physician's or pharmacist's instructions. See the full disclaimer inside the app under **Settings → medical & regulatory disclaimer**.

## Contributing

Issues and pull requests are welcome. For larger changes, open an issue first so the approach can be agreed on. Before sending a PR, run `flutter analyze` and `flutter test`.

## License

[MIT](LICENSE) © Aditya Gupta
