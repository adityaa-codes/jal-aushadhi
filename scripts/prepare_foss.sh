#!/usr/bin/env bash
# Transforms a clean checkout of Jal Aushadhi into an offline-only, zero-Firebase
# FOSS source tree suitable for F-Droid prebuild.
#
# Run from the repository root (or pass a target directory as $1).
set -euo pipefail

TARGET_DIR="${1:-$(pwd)}"
cd "$TARGET_DIR"

python3 - <<'PY'
from pathlib import Path
import re

# 1. Strip proprietary Firebase dependencies from pubspec.yaml.
pubspec = Path('pubspec.yaml')
text = pubspec.read_text(encoding='utf-8')
text = re.sub(r'^\s*firebase_core:\s*[^\n]+\n', '', text, flags=re.M)
text = re.sub(r'^\s*firebase_messaging:\s*[^\n]+\n', '', text, flags=re.M)
pubspec.write_text(text, encoding='utf-8')

# 2. Remove Google Services Gradle plugin declarations.
settings_gradle = Path('android/settings.gradle.kts')
s_text = settings_gradle.read_text(encoding='utf-8')
s_text = re.sub(r'^\s*id\("com\.google\.gms\.google-services"\)[^\n]+\n', '', s_text, flags=re.M)
settings_gradle.write_text(s_text, encoding='utf-8')

app_gradle = Path('android/app/build.gradle.kts')
g_text = app_gradle.read_text(encoding='utf-8')
g_text = re.sub(
    r'\n// Apply Google Services[^\n]*\nif \(file\("google-services\.json"\)\.exists\(\)[^\n]*\) \{\n\s*apply\(plugin = "com\.google\.gms\.google-services"\)\n\}\n',
    '\n',
    g_text,
)
app_gradle.write_text(g_text, encoding='utf-8')

# 3. Strip network permissions and messaging metadata from AndroidManifest.xml.
manifest = Path('android/app/src/main/AndroidManifest.xml')
m_text = manifest.read_text(encoding='utf-8')
m_text = re.sub(r'^\s*<!-- Permissions used strictly by opt-in Partner / Online Mode -->\n', '', m_text, flags=re.M)
m_text = re.sub(r'^\s*<uses-permission android:name="android\.permission\.INTERNET" />\n', '', m_text, flags=re.M)
m_text = re.sub(r'^\s*<uses-permission android:name="android\.permission\.ACCESS_NETWORK_STATE" />\n', '', m_text, flags=re.M)
m_text = re.sub(
    r'\n\s*<!-- Enable Firebase Installation ID[\s\S]*?android:name="firebase_messaging_installation_id_enabled"[\s\S]*?/>\n',
    '\n',
    m_text,
)
manifest.write_text(m_text, encoding='utf-8')

# 4. Replace FCM transport with a zero-dependency stub implementing PartnerPushTransport.
stub = Path('lib/data/services/partner/fcm_push_transport.dart')
stub.write_text(
"""import 'dart:async';
import 'partner_push_transport.dart';

/// Offline FOSS stub replacing the mobile push transport without external SDKs.
class FcmPushTransport implements PartnerPushTransport {
  FcmPushTransport();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<String> get onRegistrationChanged => const Stream<String>.empty();

  @override
  Stream<PartnerWakeupEvent> get onWakeup =>
      const Stream<PartnerWakeupEvent>.empty();

  @override
  Future<void> dispose() async {}
}
""",
    encoding='utf-8',
)

# 5. Guard against stray Google Services config files.
gs_json = Path('android/app/google-services.json')
if gs_json.exists():
    gs_json.unlink()

# 6. Verify forbidden strings are gone from build configs and transport stub.
checks = {
    'pubspec.yaml': ['firebase_core', 'firebase_messaging'],
    'android/settings.gradle.kts': ['com.google.gms'],
    'android/app/build.gradle.kts': ['com.google.gms', 'google-services'],
    'android/app/src/main/AndroidManifest.xml': [
        'android.permission.INTERNET',
        'android.permission.ACCESS_NETWORK_STATE',
        'firebase_messaging',
    ],
    'lib/data/services/partner/fcm_push_transport.dart': ['firebase_core', 'firebase_messaging'],
}
for rel, needles in checks.items():
    content = Path(rel).read_text(encoding='utf-8')
    for needle in needles:
        if needle in content:
            raise SystemExit(f'prepare_foss.sh failed: "{needle}" still present in {rel}')
print('FOSS source cleanup verified cleanly.')
PY

if [ "${SKIP_PUB_GET:-0}" != "1" ]; then
  FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
  "$FLUTTER_BIN" pub get
  if grep -Eq 'firebase_core|firebase_messaging' pubspec.lock; then
    echo "prepare_foss.sh failed: Firebase packages still present in pubspec.lock" >&2
    exit 1
  fi
  echo "pubspec.lock regenerated without Firebase packages."
fi
