import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import '../../../../core/constants/app_metadata.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../core/platform/runtime_platform.dart';
import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../data/repositories/water_repository.dart';
import '../../../../data/services/backup_service.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/clinical_report_service.dart';
import '../../../../data/services/notification_service.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../data/services/widget_sync_service.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../domain/use_cases/update_settings_use_case.dart';
import '../../../core/theme/theme_controller.dart';

/// Coordinates offline settings persistence, serialized updates, vault backups, and clinical export.
class SettingsViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepo;
  final MedicineRepository _medRepo;
  final WaterRepository _waterRepo;
  final ClinicalReportService _clinicalReport;
  final NotificationService _notifications;
  final BiometricService _biometrics;
  final VibrationService _vibration;
  final WidgetSyncService _widgetSync;
  final ThemeController _themeController;
  final UpdateSettingsUseCase _updateSettingsUseCase;

  SettingsViewModel._({
    required SettingsRepository settingsRepo,
    required MedicineRepository medRepo,
    required WaterRepository waterRepo,
    required ClinicalReportService clinicalReportService,
    required NotificationService notificationService,
    required BiometricService biometricService,
    required VibrationService vibrationService,
    required WidgetSyncService widgetSyncService,
    required ThemeController themeController,
    UpdateSettingsUseCase? updateSettingsUseCase,
  })  : _settingsRepo = settingsRepo,
        _medRepo = medRepo,
        _waterRepo = waterRepo,
        _clinicalReport = clinicalReportService,
        _notifications = notificationService,
        _biometrics = biometricService,
        _vibration = vibrationService,
        _widgetSync = widgetSyncService,
        _themeController = themeController,
        _updateSettingsUseCase = updateSettingsUseCase ??
            UpdateSettingsUseCase(
              settingsRepo: settingsRepo,
              medRepo: medRepo,
              notificationService: notificationService,
              widgetSyncService: widgetSyncService,
            );

  factory SettingsViewModel({
    AppDependencies? dependencies,
    SettingsRepository? settingsRepo,
    MedicineRepository? medRepo,
    WaterRepository? waterRepo,
    ClinicalReportService? clinicalReportService,
    NotificationService? notificationService,
    BiometricService? biometricService,
    VibrationService? vibrationService,
    WidgetSyncService? widgetSyncService,
    ThemeController? themeController,
    UpdateSettingsUseCase? updateSettingsUseCase,
  }) {
    final resolvedDeps = dependencies ?? AppDependencies.legacyBridge();
    return SettingsViewModel._(
      settingsRepo: settingsRepo ?? resolvedDeps.settingsRepo,
      medRepo: medRepo ?? resolvedDeps.medicineRepo,
      waterRepo: waterRepo ?? resolvedDeps.waterRepo,
      clinicalReportService:
          clinicalReportService ?? resolvedDeps.clinicalReportService,
      notificationService: notificationService ?? resolvedDeps.notificationService,
      biometricService: biometricService ?? resolvedDeps.biometricService,
      vibrationService: vibrationService ?? resolvedDeps.vibrationService,
      widgetSyncService: widgetSyncService ?? resolvedDeps.widgetSyncService,
      themeController: themeController ?? resolvedDeps.themeController,
      updateSettingsUseCase: updateSettingsUseCase,
    );
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoaded = false;
  bool get hasLoaded => _hasLoaded;

  bool _isExportingPdf = false;
  bool get isExportingPdf => _isExportingPdf;

  bool _isExportingBackup = false;
  bool get isExportingBackup => _isExportingBackup;

  bool _isBuildingDiagnostics = false;
  bool get isBuildingDiagnostics => _isBuildingDiagnostics;

  bool _isClearingData = false;
  bool get isClearingData => _isClearingData;

  String? _pdfExportError;
  String? get pdfExportError => _pdfExportError;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  UserSettings _settings = const UserSettings();
  UserSettings get settings => _settings;

  Map<String, dynamic> _storageStats = {'totalRecords': 0, 'estimatedKb': 0};
  Map<String, dynamic> get storageStats => _storageStats;

  bool _persistedSoundEnabled = const UserSettings().soundEnabled;
  Future<void> _updateQueue = Future<void>.value();
  UserSettings? _queuedSettings;
  bool _pendingSoundReschedule = false;
  bool _flushScheduled = false;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadSettings() async {
    _isLoading = true;
    _errorMessage = null;
    try {
      _settings = await _settingsRepo.getSettings();
      _persistedSoundEnabled = _settings.soundEnabled;
      _hasLoaded = true;
      _storageStats = await _settingsRepo.getStorageStats();
      if (_themeController.isSystemMode) {
        _applyThemeSetting(_settings.themeMode);
      }
    } catch (e, st) {
      _errorMessage = 'failed to load settings: $e';
      if (kDebugMode) {
        debugPrint('SETTINGS LOAD ERROR: $e\n$st');
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void _applyThemeSetting(String modeName) {
    if (modeName == 'light' || modeName == 'dark' || modeName == 'system') {
      _themeController.setModeByName(modeName);
    }
  }

  /// Seeds sample medicines and logs from `about & safety` (clean starts stay empty by default).
  Future<void> loadSampleData() async {
    await _settingsRepo.seedDemoRegimen(_settings.copyWith(hasCompletedOnboarding: true));
    await loadSettings();
    await rescheduleAllAlarms();
    await _widgetSync.syncWidgets();
  }

  /// Persists an updated `themeMode` (`dark`, `light`, or `system`).
  Future<void> setThemeMode(String modeName) async {
    _themeController.setModeByName(modeName);
    playSelectionHaptic();
    await updateSettings(_settings.copyWith(themeMode: modeName));
  }

  Future<Map<String, dynamic>> getStorageStats() async {
    _storageStats = await _settingsRepo.getStorageStats();
    _safeNotify();
    return _storageStats;
  }

  /// Updates settings optimistically in UI while serializing persistence and alarm reschedules.
  Future<void> updateSettings(UserSettings newSettings) {
    if (newSettings.soundEnabled != _settings.soundEnabled) {
      _pendingSoundReschedule = true;
    }
    _settings = newSettings;
    _queuedSettings = newSettings;
    _vibration.setEnabled(newSettings.hapticsEnabled);
    _applyThemeSetting(newSettings.themeMode);
    _safeNotify();

    if (!_flushScheduled) {
      _flushScheduled = true;
      _updateQueue = _updateQueue.then((_) => _flushQueuedSettings());
    }
    return _updateQueue;
  }

  Future<void> _flushQueuedSettings() async {
    _flushScheduled = false;
    while (_queuedSettings != null) {
      final latest = _queuedSettings!;
      _queuedSettings = null;
      final rescheduleMedicines =
          _pendingSoundReschedule || latest.soundEnabled != _persistedSoundEnabled;
      _pendingSoundReschedule = false;
      try {
        await _updateSettingsUseCase.execute(
          latest,
          rescheduleMedicines: rescheduleMedicines,
        );
        _persistedSoundEnabled = latest.soundEnabled;
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SettingsViewModel: failed to apply updated settings alarms: $e');
        }
        await _settingsRepo.saveSettings(latest);
        _persistedSoundEnabled = latest.soundEnabled;
        await _widgetSync.syncWidgets();
      }
    }

    if (!_disposed) {
      try {
        final refreshed = await _settingsRepo.getSettings();
        // Skip overwriting if a newer tap arrived while reloading from SQLite.
        if (_queuedSettings == null) {
          _settings = refreshed;
          _persistedSoundEnabled = refreshed.soundEnabled;
          _hasLoaded = true;
          _storageStats = await _settingsRepo.getStorageStats();
          _safeNotify();
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SettingsViewModel: failed reloading settings: $e');
        }
      }
    }
  }

  /// Enables or disables biometric vault gating after authenticating if turning on.
  Future<({bool ok, String? message})> toggleBiometricLock(bool enabled) async {
    if (enabled) {
      final authResult = await _biometrics.authenticateWithStatus(
        reason: 'enable biometric vault lock',
      );
      if (!authResult.success) {
        return (
          ok: false,
          message: authResult.message ?? 'biometric authentication failed',
        );
      }
    }
    await updateSettings(_settings.copyWith(biometricLockEnabled: enabled));
    return (ok: true, message: null);
  }

  Future<VaultExportDetails?> exportBackupWithDetails() async {
    if (_isExportingBackup) return null;
    _isExportingBackup = true;
    _safeNotify();
    try {
      playSelectionHaptic();
      final details = await _settingsRepo.exportBackupWithDetails();
      await _notifications.showVaultNotification(
        title: 'vault backup exported',
        body:
            'generated ${details.fileName} (${(details.byteLength / 1024).toStringAsFixed(1)} kb, ${details.medicineCount} meds, ${details.doseLogCount} doses, ${details.waterLogCount} water logs).',
      );
      return details;
    } finally {
      _isExportingBackup = false;
      _safeNotify();
    }
  }

  Future<BackupResult> restoreBackup(
    String jsonStr, {
    void Function(String step, double progress)? onProgress,
  }) async {
    final result = await _settingsRepo.restoreBackup(jsonStr, onProgress: onProgress);
    if (result.success) {
      await loadSettings();
      _applyThemeSetting(_settings.themeMode);
      await rescheduleAllAlarms();
      await _widgetSync.syncWidgets();
      await _vibration.success();
      final totalImported =
          result.medicineCount + result.doseLogCount + result.waterLogCount;
      await _notifications.showVaultNotification(
        title: 'vault backup restored',
        body: 'successfully imported $totalImported medical & hydration records.',
      );
    } else {
      await _vibration.alert();
      await _notifications.showVaultNotification(
        title: 'vault restore failed',
        body: result.message,
      );
    }
    return result;
  }

  Future<void> rescheduleAllAlarms() async {
    try {
      final meds = await _medRepo.getMedicines();
      await _notifications.rescheduleAll(
        settings: _settings,
        medicines: meds,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Failed to reschedule alarms: $e');
      }
    }
  }

  /// Coordinates clinical PDF export with a double-tap guard and 7-day hydration data.
  Future<bool> exportDoctorPdf() async {
    if (_isExportingPdf) return false;
    _isExportingPdf = true;
    _pdfExportError = null;
    _safeNotify();
    try {
      final meds = await _medRepo.getMedicines();
      final doseLogs = await _medRepo.getAllDoseLogs();
      final adherence = await _medRepo.getWeeklyAdherence();
      final weeklyHydration = await _waterRepo.getPast7DaysIntake();
      await _clinicalReport.previewOrPrintReport(
        medicines: meds,
        doseLogs: doseLogs,
        adherence: adherence,
        settings: _settings,
        weeklyHydration: weeklyHydration,
      );
      return true;
    } catch (e) {
      _pdfExportError = '$e';
      return false;
    } finally {
      _isExportingPdf = false;
      _safeNotify();
    }
  }

  /// Fires an immediate test alarm notification and plays tactile pulse feedback.
  Future<bool> triggerTestAlarm() async {
    try {
      unawaited(_vibration.alert());
      await _notifications.showImmediateAlert(
        id: 8888,
        title: 'dose & hydration alarm test',
        body: 'loud alarm + motor pattern (bypasses silent)',
        isCritical: true,
        soundEnabled: _settings.soundEnabled,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  void previewHaptics() => unawaited(_vibration.alert());

  void playSelectionHaptic() => unawaited(_vibration.selection());

  void playTapHaptic() => unawaited(_vibration.tap());

  /// Copies [text] to OS clipboard, returning `null` on success or error message on failure.
  Future<String?> copyToClipboard(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      playSelectionHaptic();
      return null;
    } catch (e) {
      return '$e';
    }
  }

  /// Reads plain text from OS clipboard safely.
  Future<({String? text, String? error})> readClipboardText() async {
    try {
      final data = await Clipboard.getData('text/plain');
      return (text: data?.text, error: null);
    } catch (e) {
      return (text: null, error: '$e');
    }
  }

  Future<String> buildDiagnosticsReport() async {
    _isBuildingDiagnostics = true;
    _safeNotify();
    try {
      final stats = await _settingsRepo.getStorageStats();
      _storageStats = stats;
      return '''
### Jal-Aushadhi Diagnostics Report
- App Version: ${AppMetadata.versionWithBuild}
- Environment: 100% Offline Local SQLite
- Platform OS: ${RuntimePlatform.operatingSystemLabel}
- Total Records: ${stats['totalRecords']}
- Medicines Count: ${stats['medsCount']}
- Water Logs Count: ${stats['waterCount']}
- Dose Logs Count: ${stats['dosesCount']}
- Estimated Storage: ${stats['estimatedKb']} KB
- Theme Mode: ${_settings.themeMode}
- Biometric Lock: ${_settings.biometricLockEnabled ? 'Active' : 'Disabled'}
- Auto-Reschedule On Boot: ${_settings.autoRescheduleOnBoot ? 'Active' : 'Disabled'}
- Timestamp: ${DateTime.now().toIso8601String()}
''';
    } finally {
      _isBuildingDiagnostics = false;
      _safeNotify();
    }
  }

  /// Verifies biometric identity (when enabled) and wipes all local database data safely.
  Future<({bool ok, String? error})> authenticateAndClearAllData() async {
    if (_isClearingData) {
      return (ok: false, error: 'vault wipe already in progress');
    }
    _isClearingData = true;
    _safeNotify();
    try {
      if (_settings.biometricLockEnabled) {
        final authRes = await _biometrics.authenticateWithStatus(
          reason: 'confirm wiping all vault data',
        );
        if (!authRes.success) {
          return (
            ok: false,
            error: authRes.message ??
                'biometric confirmation required to wipe data',
          );
        }
      }
      await _settingsRepo.clearAll();
      try {
        await _notifications.cancelAll();
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'SettingsViewModel: failed to cancel notifications during clear: $e',
          );
        }
      }
      _vibration.setEnabled(true);
      await _vibration.alert();
      _themeController.setModeByName('system');
      await _widgetSync.syncWidgets();
      await loadSettings();
      return (ok: true, error: null);
    } finally {
      _isClearingData = false;
      _safeNotify();
    }
  }

  Future<bool> clearAllData() async {
    if (_isClearingData) return false;
    _isClearingData = true;
    _safeNotify();
    try {
      await _settingsRepo.clearAll();
      try {
        await _notifications.cancelAll();
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'SettingsViewModel: failed to cancel notifications during clear: $e',
          );
        }
      }
      _vibration.setEnabled(true);
      await _vibration.alert();
      _themeController.setModeByName('system');
      await _widgetSync.syncWidgets();
      await loadSettings();
      return true;
    } finally {
      _isClearingData = false;
      _safeNotify();
    }
  }
}
