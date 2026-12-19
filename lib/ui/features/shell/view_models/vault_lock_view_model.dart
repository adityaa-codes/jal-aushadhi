import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/user_settings.dart';

/// Coordinates vault biometric lock state, lifecycle locking, and unavailable-hardware recovery.
class VaultLockViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepo;
  final BiometricService _biometrics;
  final NotificationService _notifications;
  final WidgetSyncService _widgetSync;
  final VoidCallback? _onVaultReset;

  bool _isGateActive;
  bool _isCheckingLockState;
  bool _isVaultUnlocked;
  bool _isBiometricLockEnabled;
  bool _isBiometricUnavailable = false;
  bool _isResettingVault = false;
  bool _isResetCompleted = false;
  String? _authErrorMessage;
  bool _disposed = false;

  VaultLockViewModel({
    required SettingsRepository settingsRepo,
    required BiometricService biometricService,
    required NotificationService notificationService,
    required WidgetSyncService widgetSyncService,
    bool isGateActive = true,
    bool? initialBiometricLockEnabled,
    VoidCallback? onVaultReset,
  })  : _settingsRepo = settingsRepo,
        _biometrics = biometricService,
        _notifications = notificationService,
        _widgetSync = widgetSyncService,
        _onVaultReset = onVaultReset,
        _isGateActive = isGateActive,
        _isCheckingLockState =
            isGateActive && initialBiometricLockEnabled == null,
        _isBiometricLockEnabled = initialBiometricLockEnabled ?? false,
        _isVaultUnlocked =
            !isGateActive || (initialBiometricLockEnabled == false);

  bool get isGateActive => _isGateActive;
  bool get isCheckingLockState => _isCheckingLockState;
  bool get isVaultUnlocked => _isVaultUnlocked;
  bool get isBiometricLockEnabled => _isBiometricLockEnabled;
  bool get isBiometricUnavailable => _isBiometricUnavailable;
  bool get isResettingVault => _isResettingVault;
  bool get isResetCompleted => _isResetCompleted;
  String? get authErrorMessage => _authErrorMessage;

  /// True when sensitive vault UI and child trees must remain hidden behind the gate.
  bool get shouldBlockContent =>
      _isGateActive &&
      (_isResetCompleted ||
          _isCheckingLockState ||
          (_isBiometricLockEnabled && !_isVaultUnlocked));

  bool get isUnlocked => !shouldBlockContent;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Enables or disables the root lock gate, failing closed when [requireCheck] is true.
  void setGateActive(bool active, {bool requireCheck = false}) {
    _isGateActive = active;
    if (!active) {
      _isCheckingLockState = false;
      _isBiometricUnavailable = false;
      _isResetCompleted = false;
      _authErrorMessage = null;
    } else if (requireCheck) {
      _isCheckingLockState = true;
      _isVaultUnlocked = false;
      _isBiometricUnavailable = false;
      _isResetCompleted = false;
      _authErrorMessage = null;
    }
    _safeNotify();
  }

  /// Applies loaded user settings to the lock policy and optionally prompts biometrics.
  void applyLoadedSettings(
    UserSettings settings, {
    bool triggerAuthIfLocked = false,
  }) {
    _isCheckingLockState = false;
    _isBiometricLockEnabled = settings.biometricLockEnabled;
    if (!_isBiometricLockEnabled) {
      _isVaultUnlocked = true;
      _isBiometricUnavailable = false;
      _authErrorMessage = null;
    }
    _safeNotify();

    if (triggerAuthIfLocked && _isGateActive && _isBiometricLockEnabled && !_isVaultUnlocked) {
      unawaited(authenticate());
    }
  }

  /// Updates the lock policy after in-app settings or onboarding edits.
  void syncBiometricSetting(UserSettings settings) {
    final nextEnabled = settings.biometricLockEnabled;
    if (_isBiometricLockEnabled == nextEnabled) return;
    _isBiometricLockEnabled = nextEnabled;
    if (!nextEnabled) {
      _isBiometricUnavailable = false;
      _authErrorMessage = null;
      _isVaultUnlocked = true;
    }
    _safeNotify();
  }

  /// Prompts OS biometric or credential verification to unlock the vault.
  Future<bool> authenticate({
    String reason = 'unlock health records and dose logs',
  }) async {
    final result = await _biometrics.authenticateWithStatus(reason: reason);
    if (_disposed) return false;

    if (result.success) {
      _isVaultUnlocked = true;
      _isBiometricUnavailable = false;
      _authErrorMessage = null;
      _safeNotify();
      return true;
    }

    _isBiometricUnavailable =
        result.status == BiometricAuthStatus.unavailable;
    if (result.status != BiometricAuthStatus.inProgress) {
      _authErrorMessage = result.message;
    }
    _safeNotify();
    return false;
  }

  /// Locks immediately when backgrounded and authenticates before reloading on resume.
  void handleLifecycleState(
    AppLifecycleState state, {
    VoidCallback? onResumedUnlocked,
  }) {
    if (!_isGateActive) return;

    if (state == AppLifecycleState.resumed) {
      if (_isBiometricLockEnabled && !_isVaultUnlocked) {
        if (!_biometrics.isAuthenticating) {
          unawaited(authenticate());
        }
        return;
      }
      onResumedUnlocked?.call();
      return;
    }

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (_isBiometricLockEnabled && !_biometrics.isAuthenticating) {
        _isVaultUnlocked = false;
        _authErrorMessage = null;
        _safeNotify();
      }
    }
  }

  /// Erases all local vault data so a user locked out by removed biometrics can recover.
  Future<bool> resetLocalVault() async {
    if (_isResettingVault) return false;
    _isResettingVault = true;
    _safeNotify();
    try {
      await _settingsRepo.clearAll();
      try {
        await _notifications.cancelAll();
      } catch (_) {}
      try {
        await _widgetSync.syncWidgets();
      } catch (_) {}

      _isBiometricLockEnabled = false;
      _isBiometricUnavailable = false;
      _isCheckingLockState = false;
      _isResetCompleted = _onVaultReset != null;
      _isVaultUnlocked = _onVaultReset == null;
      _authErrorMessage = null;
      _onVaultReset?.call();
      return true;
    } finally {
      _isResettingVault = false;
      _safeNotify();
    }
  }
}
