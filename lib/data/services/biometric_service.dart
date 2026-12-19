import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../../core/platform/runtime_platform.dart';

/// Structured outcome of a biometric or device-credential unlock attempt.
enum BiometricAuthStatus {
  success,
  unavailable,
  cancelledOrFailed,
  inProgress,
  timedOut,
  error,
}

/// Value object pairing [BiometricAuthStatus] with a human-readable message.
class BiometricAuthResult {
  final BiometricAuthStatus status;
  final String? message;

  const BiometricAuthResult(this.status, [this.message]);

  bool get success => status == BiometricAuthStatus.success;
}

/// Encapsulates device biometric and OS lock verification with serialized cancellation and timeouts.
class BiometricService {
  static BiometricService instance = BiometricService();

  static const Duration _availabilityTimeout = Duration(seconds: 3);

  final LocalAuthentication _auth;
  final Duration _authTimeout;
  bool _isAuthenticating = false;
  Future<bool>? _pendingStop;

  BiometricService({
    LocalAuthentication? auth,
    Duration authTimeout = const Duration(seconds: 30),
  })  : _auth = auth ?? LocalAuthentication(),
        _authTimeout = authTimeout;

  bool get isAuthenticating => _isAuthenticating;

  void _logDebug(String message, [Object? error]) {
    if (!kDebugMode) return;
    if (error is MissingPluginException && RuntimePlatform.isTestEnvironment) {
      return;
    }
    debugPrint(error == null ? message : '$message: $error');
  }

  /// Checks if hardware and device security is configured and ready.
  Future<bool> isAvailable() async {
    try {
      final isSupported = await _auth
          .isDeviceSupported()
          .timeout(_availabilityTimeout);
      final canCheck = await _auth.canCheckBiometrics
          .timeout(_availabilityTimeout);
      return isSupported || canCheck;
    } on TimeoutException catch (e) {
      _logDebug('Biometric availability check timed out', e);
      return false;
    } on MissingPluginException catch (e) {
      _logDebug('Biometric availability plugin unavailable', e);
      return false;
    } catch (e) {
      _logDebug('Biometric check error', e);
      return false;
    }
  }

  /// Serializes cancellation of any currently pending biometric prompt.
  Future<bool> stopAuthentication() =>
      _stopAuthenticationSerialized(resetAuthenticatingFlag: true);

  Future<bool> _stopAuthenticationSerialized({
    required bool resetAuthenticatingFlag,
  }) {
    final activeStop = _pendingStop;
    if (activeStop != null) return activeStop;

    final stopFuture = () async {
      try {
        return await _auth.stopAuthentication().timeout(_availabilityTimeout);
      } catch (e) {
        _logDebug('Biometric stop error', e);
        return false;
      } finally {
        if (resetAuthenticatingFlag) {
          _isAuthenticating = false;
        }
        _pendingStop = null;
      }
    }();
    _pendingStop = stopFuture;
    return stopFuture;
  }

  /// Prompts user for biometric scan or device PIN fallback with hung-prompt timeout protection.
  Future<BiometricAuthResult> authenticateWithStatus({
    String reason = 'unlock health & prescription vault',
  }) async {
    final activeStop = _pendingStop;
    if (activeStop != null) {
      await activeStop;
    }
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
        isSupported = await _auth
            .isDeviceSupported()
            .timeout(_availabilityTimeout);
        canCheck = await _auth.canCheckBiometrics
            .timeout(_availabilityTimeout);
      } on TimeoutException catch (e) {
        _logDebug('Biometric availability check timed out', e);
        return const BiometricAuthResult(
          BiometricAuthStatus.timedOut,
          'biometric hardware check timed out; try again',
        );
      } on MissingPluginException catch (e) {
        _logDebug('Biometric availability plugin unavailable', e);
        return const BiometricAuthResult(
          BiometricAuthStatus.unavailable,
          'no device lock or biometric authentication configured',
        );
      }

      if (!isSupported && !canCheck) {
        return const BiometricAuthResult(
          BiometricAuthStatus.unavailable,
          'no device lock or biometric authentication configured',
        );
      }

      final ok = await _authenticateWithTimeout(reason: reason);
      return ok
          ? const BiometricAuthResult(BiometricAuthStatus.success)
          : const BiometricAuthResult(
              BiometricAuthStatus.cancelledOrFailed,
              'authentication cancelled or did not match',
            );
    } on TimeoutException catch (e) {
      _logDebug('Biometric authentication prompt timed out', e);
      await _bestEffortCancelTimedOutPrompt();
      return const BiometricAuthResult(
        BiometricAuthStatus.timedOut,
        'authentication timed out; try again',
      );
    } on PlatformException catch (e) {
      return _handlePlatformException(e, reason: reason);
    } catch (e) {
      _logDebug('Biometric authentication error', e);
      return const BiometricAuthResult(
        BiometricAuthStatus.error,
        'biometric authentication error',
      );
    } finally {
      _isAuthenticating = false;
    }
  }

  Future<bool> _authenticateWithTimeout({required String reason}) {
    return _auth
        .authenticate(
          localizedReason: reason,
          biometricOnly: false,
          persistAcrossBackgrounding: true,
        )
        .timeout(_authTimeout);
  }

  Future<void> _bestEffortCancelTimedOutPrompt() async {
    try {
      await _stopAuthenticationSerialized(resetAuthenticatingFlag: false);
    } catch (e) {
      _logDebug('Failed clearing timed-out biometric prompt', e);
    }
  }

  Future<BiometricAuthResult> _handlePlatformException(
    PlatformException e, {
    required String reason,
  }) async {
    if (e.code == 'authInProgress') {
      _logDebug('Biometric session in progress, cancelling existing session');
      await _bestEffortCancelTimedOutPrompt();
      await Future<void>.delayed(const Duration(milliseconds: 250));
      try {
        final retried = await _authenticateWithTimeout(reason: reason);
        return retried
            ? const BiometricAuthResult(BiometricAuthStatus.success)
            : const BiometricAuthResult(
                BiometricAuthStatus.cancelledOrFailed,
                'authentication cancelled or did not match',
              );
      } on TimeoutException {
        await _bestEffortCancelTimedOutPrompt();
        return const BiometricAuthResult(
          BiometricAuthStatus.timedOut,
          'authentication timed out; try again',
        );
      } catch (inner) {
        _logDebug('Biometric retry error', inner);
        return BiometricAuthResult(
          BiometricAuthStatus.error,
          'biometric authentication failed: $inner',
        );
      }
    }
    _logDebug('Biometric platform error', e);
    return BiometricAuthResult(
      BiometricAuthStatus.error,
      e.message ?? 'biometric error (${e.code})',
    );
  }

  /// Prompts user for biometric scan or device PIN fallback.
  Future<bool> authenticate({String reason = 'unlock health & prescription vault'}) async {
    final res = await authenticateWithStatus(reason: reason);
    return res.success;
  }
}
