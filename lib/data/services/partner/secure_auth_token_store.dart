import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'auth_token_store.dart';

/// Platform Keystore / Keychain token store using `flutter_secure_storage` v11.
///
/// Uses standard RSA-OAEP + AES-GCM without per-operation biometric gating so
/// background wakeup handlers can read tokens cleanly without a UI prompt.
class SecureAuthTokenStore implements AuthTokenStore {
  SecureAuthTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                resetOnError: false,
                enforceBiometrics: false,
                requireBiometricsPerOperation: false,
              ),
            );

  static const String _storageKey = 'jal_aushadhi_partner_tokens_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<AuthTokens?> read() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return null;
      final map = json.decode(raw) as Map<String, dynamic>;
      return AuthTokens(
        accessToken: map['accessToken'] as String,
        refreshToken: map['refreshToken'] as String,
        expiresAtMs: (map['expiresAtMs'] as num).toInt(),
        deviceId: map['deviceId'] as String,
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}';
      if (msg.contains('KeyPermanentlyInvalidated') ||
          msg.contains('BAD_DECRYPT') ||
          msg.contains('javax.crypto')) {
        throw KeystoreInvalidatedException(msg);
      }
      rethrow;
    } on FormatException {
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(AuthTokens tokens) async {
    final encoded = json.encode({
      'accessToken': tokens.accessToken,
      'refreshToken': tokens.refreshToken,
      'expiresAtMs': tokens.expiresAtMs,
      'deviceId': tokens.deviceId,
    });
    await _storage.write(key: _storageKey, value: encoded);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _storageKey);
  }
}
