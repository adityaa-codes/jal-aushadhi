# F-Droid offline build guide

The offline FOSS build of Jal Aushadhi strips `firebase_core`, `firebase_messaging`, `com.google.gms.google-services`, `INTERNET`, `ACCESS_NETWORK_STATE`, and hides Partner Mode at compile time via `--dart-define=OFFLINE_ONLY=true`.

## GitHub-hosted F-Droid repository (active path)

[`.github/workflows/fdroid-repo.yml`](../../.github/workflows/fdroid-repo.yml) publishes a signed F-Droid repository to GitHub Pages on every `v*` tag (and on manual `workflow_dispatch`):

1. Enable **Settings -> Pages -> Source: GitHub Actions** once in the GitHub repository.
2. Ensure the existing `ANDROID_KEYSTORE_*` secrets are present (optionally add `FDROID_REPO_KEYSTORE_BASE64`, `FDROID_REPO_STORE_PASSWORD`, `FDROID_REPO_KEY_ALIAS`, and `FDROID_REPO_KEY_PASSWORD` to use a separate index-signing key).
3. Run **Actions -> Publish F-Droid Repo** (or push the next `v*` tag). The repo index is published at `https://adityaa-codes.github.io/jal-aushadhi/fdroid/repo`, and the fingerprint plus `fdroidrepos://` link appear at `https://adityaa-codes.github.io/jal-aushadhi/`.

## Local verification

Copy the repo to a scratch directory so your working tree stays intact, run the cleanup script, and build the offline APK:

```bash
bash scripts/prepare_foss.sh
flutter build apk --release --dart-define=OFFLINE_ONLY=true --target-platform android-arm64 --split-per-abi
```

Verify the built APK requests zero `INTERNET` permission:

```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Note: `androidx.work:work-runtime` (via `home_widget`) merges `ACCESS_NETWORK_STATE` and `FOREGROUND_SERVICE` into the manifest automatically. It is left intact so `WorkManager` does not fail at runtime; it grants no internet access.

## Submitting to F-Droid

1. Tag a release that includes `scripts/prepare_foss.sh`, `fastlane/metadata/android/en-US/`, and the `OFFLINE_ONLY` flag (for example `v2.1.1+7`), since F-Droid reads Fastlane metadata and `prepare_foss.sh` from the release tag rather than `main`.
2. Update `commit`, `versionName`, `versionCode`, `CurrentVersion`, and `CurrentVersionCode` in `docs/fdroid/com.jalaushadhi.jal_aushadhi.yml` to match that new tag (and copy `changelogs/<versionCode>.txt` in `fastlane/metadata/android/en-US/changelogs/`).
3. Double-check that F-Droid's `fdroiddata` repo supports `flutter@3.50.1` as a `srclibs` tag, or switch `srclibs` to `flutter@stable` with a `git -C $$flutter$$ checkout -f 3.50.1` step.
4. Fork `https://gitlab.com/fdroid/fdroiddata`, copy the recipe to `metadata/com.jalaushadhi.jal_aushadhi.yml`, and open a Merge Request.
5. Note on updates: because F-Droid signs source-built APKs with its own key, users who install from F-Droid cannot update in place over a GitHub Release APK signed with your release keystore.
