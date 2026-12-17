import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

enum BiometricAuthStatus {
  success,
  unavailable,
  cancelledOrFailed,
  inProgress,
  timedOut,
  error,
}

class BiometricAuthResult {
  final BiometricAuthStatus status;
  final String? message;

  const BiometricAuthResult(this.status, [this.message]);

  bool get success => status == BiometricAuthStatus.success;
}

class BiometricService {
  static BiometricService instance = BiometricService();

  static const Duration _availabilityTimeout = Duration(seconds: 3);

  final LocalAuthentication _auth;
  bool _isAuthenticating = false;

  BiometricService({LocalAuthentication? auth}) : _auth = auth ?? LocalAuthentication();

  bool get isAuthenticating => _isAuthenticating;

  void _logDebug(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  /// Checks if hardware and device security is configured and ready
  Future<bool> isAvailable() async {
    try {
      final isSupported = await _auth
          .isDeviceSupported()
          .timeout(_availabilityTimeout);
      final canCheck = await _auth.canCheckBiometrics
          .timeout(_availabilityTimeout);
      return isSupported || canCheck;
    } on TimeoutException catch (e) {
      _logDebug('Biometric availability check timed out: $e');
      return false;
    } catch (e) {
      _logDebug('Biometric check error: $e');
      return false;
    }
  }

  /// Cancels any currently pending or orphaned biometric authentication dialog
  Future<bool> stopAuthentication() async {
    try {
      final stopped = await _auth.stopAuthentication();
      _isAuthenticating = false;
      return stopped;
    } catch (e) {
      _logDebug('Biometric stop error: $e');
      _isAuthenticating = false;
      return false;
    }
  }

  /// Prompts user for biometric scan or device PIN/passcode fallback and returns status
  Future<BiometricAuthResult> authenticateWithStatus({
    String reason = 'unlock health & prescription vault',
  }) async {
    if (_isAuthenticating) {
      return const BiometricAuthResult(
        BiometricAuthStatus.inProgress,
        'authentication already in progress',
      );
    }
    _isAuthenticating = true;
    try {
      bool isSupported;
      bool canCheck;
      try {
        isSupported = await _auth.isDeviceSupported().timeout(_availabilityTimeout);
        canCheck = await _auth.canCheckBiometrics.timeout(_availabilityTimeout);
      } on TimeoutException catch (e) {
        _logDebug('Biometric availability check timed out: $e');
        return const BiometricAuthResult(
          BiometricAuthStatus.timedOut,
          'biometric hardware check timed out; try again',
        );
      }

      if (!isSupported && !canCheck) {
        return const BiometricAuthResult(
          BiometricAuthStatus.unavailable,
          'no device lock or biometric authentication configured',
        );
      }

      final ok = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
      return ok
          ? const BiometricAuthResult(BiometricAuthStatus.success)
          : const BiometricAuthResult(
              BiometricAuthStatus.cancelledOrFailed,
              'authentication cancelled or did not match',
            );
    } on PlatformException catch (e) {
      if (e.code == 'authInProgress') {
        _logDebug('Biometric session in progress, cancelling existing session...');
        await _auth.stopAuthentication();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        try {
          final retried = await _auth.authenticate(
            localizedReason: reason,
            biometricOnly: false,
            persistAcrossBackgrounding: true,
          );
          return retried
              ? const BiometricAuthResult(BiometricAuthStatus.success)
              : const BiometricAuthResult(
                  BiometricAuthStatus.cancelledOrFailed,
                  'authentication cancelled or did not match',
                );
        } catch (inner) {
          _logDebug('Biometric retry error: $inner');
          return BiometricAuthResult(
            BiometricAuthStatus.error,
            'biometric authentication failed: ${inner.toString()}',
          );
        }
      }
      _logDebug('Biometric platform error: $e');
      return BiometricAuthResult(
        BiometricAuthStatus.error,
        e.message ?? 'biometric error (${e.code})',
      );
    } catch (e) {
      _logDebug('Biometric authentication error: $e');
      return BiometricAuthResult(
        BiometricAuthStatus.error,
        'biometric authentication error',
      );
    } finally {
      _isAuthenticating = false;
    }
  }

  /// Prompts user for biometric scan or device PIN/passcode fallback
  Future<bool> authenticate({String reason = 'unlock health & prescription vault'}) async {
    final res = await authenticateWithStatus(reason: reason);
    return res.success;
  }
}
