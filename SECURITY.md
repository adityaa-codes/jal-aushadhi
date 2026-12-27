# Security policy

## Scope and dual-mode architecture

Jal Aushadhi supports two modes inside one Android application:

- **Offline mode (default)**: Stores medication schedules, dose logs, hydration logs, and user preferences exclusively inside an on-device SQLite database (`jal_aushadhi.db`). No network requests are sent while in Offline mode.
- **Partner / Online mode (opt-in)**: Requires internet connectivity (`INTERNET` and `ACCESS_NETWORK_STATE`) and syncs medication regimens, dose logs, water logs, and hydration profiles (excluding device-local sound, haptics, theme, and biometric lock settings) to Cloudflare Workers and Cloudflare D1 under `jal-aushadhi-api.adityaaships.com`.

Key storage and security characteristics verified in the repository:

- **Transport and cloud storage**: Partner Mode traffic uses HTTPS/TLS in transit and platform-managed encryption at rest in Cloudflare D1 and Durable Objects. It is **not** end-to-end encrypted because the server must evaluate scheduled missed-dose alerts, hydration deficits, and partner permissions.
- **Authentication and sessions**: Accounts use email and password (minimum 8 characters) without email verification or outbound email sending. Passwords are stored as peppered PBKDF2-SHA-256 hashes (random 16-byte salt, 100,000 iterations, the Cloudflare Workers WebCrypto ceiling). A one-time 16-character recovery code is issued at signup (and rotated on every reset) and stored only as a peppered HMAC-SHA-256 hash. Access tokens expire after 15 minutes; 30-day rotating refresh tokens live in Android Keystore and reusing an old refresh token revokes the session chain. Losing both password and recovery code leaves no backdoor admin recovery, though on-device SQLite data stays readable offline.
- **Partner RBAC and audit trail**: All partner permissions (`can_view_meds`, `can_manage_meds`, `can_view_water`, `can_manage_water_settings`, `can_view_logs`, `can_log_on_behalf`, `can_receive_alerts`) are enforced server-side on every request. Remote edits default to propose-and-approve (with optional per-link direct apply) and write immutable `audit_logs` records showing who changed what and when.
- **Push wakeups**: Firebase Cloud Messaging (FCM HTTP v1) carries opaque wakeup identifiers only (`type`, `ownerUserId`, `alertId`, `rev`, `kind`). Medicine names and dosages are never placed inside FCM payloads.
- **Retention and deletion**: Server `dose_logs`, `water_logs`, and `audit_logs` expire after 18 months rolling; delivered `alerts` expire after 30 days. Users can export cloud data as JSON or delete their account and D1/Durable Object records permanently.
- **Application-layer vault lock**: Optional biometric gating (`local_auth`) hides the in-app interface while locked (`VaultLockGateView`), blocks content on cold start until preferences load, and re-locks on app backgrounding (`inactive`, `paused`, `hidden`).
- **Database storage**: SQLite records on disk rely on the operating system app sandbox (and device full-disk encryption where configured) rather than SQLCipher database-file encryption. Rooted devices or physical access to an unlocked OS session can inspect app sandbox storage.
- **Portable JSON backups**: Exported `jal_aushadhi_vault_*.json` files are plaintext JSON envelopes paired with a `SHA-256` integrity checksum for corruption detection, not cryptographic confidentiality or tamper-proof authentication. Auth tokens, sync queues, and partner mirrors are excluded from backup exports.
- **Android backup exclusion**: `android:allowBackup="false"` with explicit `data_extraction_rules.xml` and `backup_rules.xml` excludes app data from Android cloud backup and device-to-device transfer.
- **Android release signing**: Production builds require `android/key.properties` backed by a release keystore. Unconfigured local or verification builds fail closed unless `-PallowDebugReleaseSigning=true` is passed explicitly.

## Supported versions

| Version | Status |
| --- | --- |
| `1.1.x` | Released (offline-only) |
| `2.1.x` | Current release (dual-mode offline + opt-in Partner Mode) |

## Reporting a vulnerability

If you find a security issue, local bypass, permission leak, or build integrity defect, report it privately before opening a public issue:

- **Maintainer**: Aditya Gupta
- **Email**: [adityaa.developer@gmail.com](mailto:adityaa.developer@gmail.com)
- **Repository**: <https://github.com/adityaa-codes/jal-aushadhi>

Please include:

1. A clear summary of the affected component or file path.
2. Steps or a minimal test case to reproduce the behavior.
3. Expected versus observed behavior and any platform details (Android API level, OS, or Flutter version).

We aim to acknowledge reports promptly, investigate reproducibility, and coordinate disclosure once a fix is verified on `main` and shipped in a GitHub Release.
