/// Persisted OAuth-style session tokens stored in platform secure storage.
class AuthTokens {
  final String accessToken;
  final String refreshToken;
  final int expiresAtMs;
  final String deviceId;

  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAtMs,
    required this.deviceId,
  });

  bool isExpiredAt(int nowMs, {int skewMs = 30000}) => expiresAtMs - skewMs <= nowMs;
}

/// Raised when OS Keystore/Keychain invalidates stored credentials (e.g. biometric reset).
class KeystoreInvalidatedException implements Exception {
  final String message;
  const KeystoreInvalidatedException([this.message = 'Secure storage key invalidated']);

  @override
  String toString() => 'KeystoreInvalidatedException: $message';
}

/// Contract for storing session tokens outside SQLite and plaintext JSON backups.
abstract class AuthTokenStore {
  Future<AuthTokens?> read();
  Future<void> write(AuthTokens tokens);
  Future<void> clear();
}

/// Offline-safe in-memory token store used in tests and unconfigured builds.
class InMemoryAuthTokenStore implements AuthTokenStore {
  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> read() async => _tokens;

  @override
  Future<void> write(AuthTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<void> clear() async {
    _tokens = null;
  }
}
