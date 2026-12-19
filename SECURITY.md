# Security policy

## Scope and local-first architecture

Jal Aushadhi stores medication schedules, dose logs, hydration logs, and user preferences exclusively inside an on-device SQLite database (`jal_aushadhi.db`). There is no backend server, user account system, cloud sync, or third-party analytics SDK.

Key storage and security characteristics verified in the repository:

- **Application-layer vault lock**: Optional biometric gating (`local_auth`) hides the in-app interface while locked (`VaultLockGateView`), blocks content on cold start until preferences load, and re-locks on app backgrounding (`inactive`, `paused`, `hidden`).
- **Database storage**: SQLite records on disk rely on the operating system app sandbox (and device full-disk encryption where configured) rather than SQLCipher database-file encryption. Rooted devices or physical access to an unlocked OS session can inspect app sandbox storage.
- **Portable JSON backups**: Exported `jal_aushadhi_vault_*.json` files are plaintext JSON envelopes paired with a `SHA-256` integrity checksum for corruption detection, not cryptographic confidentiality or tamper-proof authentication. Store exported backups securely.
- **Android backup exclusion**: `android:allowBackup="false"` with explicit `data_extraction_rules.xml` and `backup_rules.xml` excludes app data from Android cloud backup and device-to-device transfer.
- **Android release signing**: Production builds require `android/key.properties` backed by a release keystore. Unconfigured local or verification builds fail closed unless `-PallowDebugReleaseSigning=true` is passed explicitly.

## Supported versions

| Version | Status |
| --- | --- |
| `1.1.x` | Supported on `main` |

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
