import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class BiometricService {
  static BiometricService instance = BiometricService();

  final LocalAuthentication _auth;
  bool _isAuthenticating = false;

  BiometricService({LocalAuthentication? auth}) : _auth = auth ?? LocalAuthentication();

  bool get isAuthenticating => _isAuthenticating;

  /// Checks if hardware and device security is configured and ready
  Future<bool> isAvailable() async {
    try {
      final isSupported = await _auth
          .isDeviceSupported()
          .timeout(const Duration(milliseconds: 250), onTimeout: () => false);
      final canCheck = await _auth.canCheckBiometrics
          .timeout(const Duration(milliseconds: 250), onTimeout: () => false);
      return isSupported || canCheck;
    } catch (e) {
      debugPrint('Biometric check error: $e');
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
      debugPrint('Biometric stop error: $e');
      _isAuthenticating = false;
      return false;
    }
  }

  /// Prompts user for biometric scan or device PIN/passcode fallback
  Future<bool> authenticate({String reason = 'unlock health & prescription vault'}) async {
    if (_isAuthenticating) {
      return false;
    }
    _isAuthenticating = true;
    try {
      final available = await isAvailable();
      if (!available) {
        return false;
      }

      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } on PlatformException catch (e) {
      if (e.code == 'authInProgress') {
        debugPrint('Biometric session in progress, cancelling existing session...');
        await _auth.stopAuthentication();
        await Future.delayed(const Duration(milliseconds: 250));
        try {
          return await _auth.authenticate(
            localizedReason: reason,
            biometricOnly: false,
            persistAcrossBackgrounding: true,
          );
        } catch (inner) {
          debugPrint('Biometric retry error: $inner');
          return false;
        }
      }
      debugPrint('Biometric platform error: $e');
      return false;
    } catch (e) {
      debugPrint('Biometric authentication error: $e');
      return false;
    } finally {
      _isAuthenticating = false;
    }
  }
}
