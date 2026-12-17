import 'package:flutter/foundation.dart';
import '../../../../data/repositories/settings_repository.dart';
import '../../../../domain/models/user_settings.dart';
import '../../../../data/services/vibration_service.dart';
import '../../../../data/services/notification_service.dart';

import '../../../../data/repositories/medicine_repository.dart';
import '../../../../data/services/backup_service.dart';
import '../../../../data/services/widget_sync_service.dart';

class SettingsViewModel extends ChangeNotifier {
  final SettingsRepository _settingsRepo;
  final MedicineRepository _medRepo;

  SettingsViewModel({
    SettingsRepository? settingsRepo,
    MedicineRepository? medRepo,
  })  : _settingsRepo = settingsRepo ?? SettingsRepository(),
        _medRepo = medRepo ?? MedicineRepository();

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  UserSettings _settings = const UserSettings();
  UserSettings get settings => _settings;

  Map<String, dynamic> _storageStats = {'totalRecords': 0, 'estimatedKb': 0};
  Map<String, dynamic> get storageStats => _storageStats;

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
    try {
      _settings = await _settingsRepo.getSettings();
      _storageStats = await _settingsRepo.getStorageStats();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<Map<String, dynamic>> getStorageStats() async {
    _storageStats = await _settingsRepo.getStorageStats();
    _safeNotify();
    return _storageStats;
  }

  Future<void> updateSettings(UserSettings newSettings) async {
    _settings = newSettings;
    VibrationService.instance.isEnabled = newSettings.hapticsEnabled;
    notifyListeners();
    await _settingsRepo.saveSettings(newSettings);
    try {
      await NotificationService.instance.scheduleAllWaterCadence(newSettings);
    } catch (_) {}
    await WidgetSyncService.instance.syncWidgets();
    await loadSettings();
  }

  Future<String> exportBackup() async {
    return await _settingsRepo.exportBackup();
  }

  Future<VaultExportDetails> exportBackupWithDetails() async {
    return await _settingsRepo.exportBackupWithDetails();
  }

  Future<BackupResult> restoreBackup(
    String jsonStr, {
    void Function(String step, double progress)? onProgress,
  }) async {
    final result = await _settingsRepo.restoreBackup(jsonStr, onProgress: onProgress);
    if (result.success) {
      await loadSettings();
      await rescheduleAllAlarms();
    }
    return result;
  }

  Future<void> rescheduleAllAlarms() async {
    try {
      final meds = await _medRepo.getMedicines();
      await NotificationService.instance
          .rescheduleAll(
            settings: _settings,
            medicines: meds,
          )
          .timeout(const Duration(milliseconds: 300), onTimeout: () {});
    } catch (_) {}
  }

  Future<void> clearAllData() async {
    await _settingsRepo.clearAll();
    await loadSettings();
  }
}
