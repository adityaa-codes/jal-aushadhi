import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import '../../../../core/constants/app_metadata.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../core/platform/runtime_platform.dart';
import '../../../../data/services/notification_service.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../medicine/view_models/medicine_view_model.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../../water/view_models/water_view_model.dart';
import 'vault_lock_view_model.dart';

/// Coordinates root shell tabs, deep-link widget URIs, notification routing, and vault reload gating.
class ShellViewModel extends ChangeNotifier {
  final AppDependencies dependencies;
  final DashboardViewModel dashboardVm;
  final MedicineViewModel medicineVm;
  final WaterViewModel waterVm;
  final SettingsViewModel settingsVm;
  final VaultLockViewModel vaultLockVm;

  final bool _ownsDashboardVm;
  final bool _ownsMedicineVm;
  final bool _ownsWaterVm;
  final bool _ownsSettingsVm;
  final bool _ownsVaultLockVm;

  int _currentIndex = 0;
  bool _hasMountedAuthenticatedShell = false;
  late bool _wasBlocked;
  Uri? _pendingWidgetUri;
  NotificationNavigationRoute? _pendingNotificationRoute;
  StreamSubscription<Uri?>? _widgetSubscription;
  StreamSubscription<NotificationNavigationRoute>? _notificationNavSubscription;
  bool _disposed = false;

  ShellViewModel({
    required this.dependencies,
    DashboardViewModel? dashboardVm,
    MedicineViewModel? medicineVm,
    WaterViewModel? waterVm,
    SettingsViewModel? settingsVm,
    VaultLockViewModel? vaultLockVm,
    bool? initialBiometricLockEnabled,
    VoidCallback? onVaultWiped,
  })  : _ownsDashboardVm = dashboardVm == null,
        _ownsMedicineVm = medicineVm == null,
        _ownsWaterVm = waterVm == null,
        _ownsSettingsVm = settingsVm == null,
        _ownsVaultLockVm = vaultLockVm == null,
        dashboardVm = dashboardVm ?? DashboardViewModel(dependencies: dependencies),
        medicineVm = medicineVm ?? MedicineViewModel(dependencies: dependencies),
        waterVm = waterVm ?? WaterViewModel(dependencies: dependencies),
        settingsVm = settingsVm ?? SettingsViewModel(dependencies: dependencies),
        vaultLockVm = vaultLockVm ??
            VaultLockViewModel(
              settingsRepo: dependencies.settingsRepo,
              biometricService: dependencies.biometricService,
              notificationService: dependencies.notificationService,
              widgetSyncService: dependencies.widgetSyncService,
              initialBiometricLockEnabled: _resolveInitialBiometricLock(
                settingsVm: settingsVm,
                initialBiometricLockEnabled: initialBiometricLockEnabled,
                dependencies: dependencies,
              ),
              onVaultReset: onVaultWiped,
            ) {
    _wasBlocked = this.vaultLockVm.shouldBlockContent;
    _hasMountedAuthenticatedShell = !_wasBlocked;
    this.vaultLockVm.addListener(_onVaultLockChanged);
    this.settingsVm.addListener(_onSettingsChanged);

    if (!RuntimePlatform.isTestEnvironment && RuntimePlatform.supportsHomeWidgets) {
      _widgetSubscription = HomeWidget.widgetClicked.listen(handleWidgetUri);
      HomeWidget.initiallyLaunchedFromHomeWidget().then(handleWidgetUri);
    }
    _notificationNavSubscription = dependencies
        .notificationService
        .navigationStream
        .listen(handleNotificationRoute);
    final pendingNav =
        dependencies.notificationService.consumePendingNavigation();
    if (pendingNav != null) {
      handleNotificationRoute(pendingNav);
    }
  }

  static bool? _resolveInitialBiometricLock({
    required SettingsViewModel? settingsVm,
    required bool? initialBiometricLockEnabled,
    required AppDependencies dependencies,
  }) {
    if (settingsVm != null) {
      return settingsVm.hasLoaded
          ? settingsVm.settings.biometricLockEnabled
          : null;
    }
    return initialBiometricLockEnabled ??
        dependencies.dbService.cachedSettings?.biometricLockEnabled;
  }

  int get currentIndex => _currentIndex;
  bool get hasMountedAuthenticatedShell => _hasMountedAuthenticatedShell;
  bool get isUnlocked => vaultLockVm.isUnlocked;
  bool get shouldBlockContent => vaultLockVm.shouldBlockContent;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> initializeAfterFirstFrame() async {
    await settingsVm.loadSettings();
    if (_disposed) return;
    if (dependencies.themeController.isSystemMode) {
      dependencies.themeController.setModeByName(settingsVm.settings.themeMode);
    }
    vaultLockVm.applyLoadedSettings(
      settingsVm.settings,
      triggerAuthIfLocked: true,
    );
    if (!AppMetadata.isOfflineOnly) {
      unawaited(dependencies.partnerPushCoordinator.startIfOnline());
    }
  }

  void selectTab(int index) {
    if (vaultLockVm.shouldBlockContent) return;
    if (_currentIndex != index) {
      _currentIndex = index;
      _safeNotify();
    }
    switch (index) {
      case 0:
        dashboardVm.loadDashboard();
      case 1:
        medicineVm.loadMedicines();
      case 2:
        waterVm.loadWaterData();
      case 3:
        settingsVm.loadSettings();
    }
  }

  void reloadAll() {
    dashboardVm.loadDashboard();
    medicineVm.loadMedicines();
    waterVm.loadWaterData();
    settingsVm.loadSettings();
  }

  void handleLifecycleState(AppLifecycleState state) {
    vaultLockVm.handleLifecycleState(
      state,
      onResumedUnlocked: reloadAll,
    );
  }

  void handleWidgetUri(Uri? uri) {
    if (uri == null) return;
    if (vaultLockVm.shouldBlockContent) {
      _pendingWidgetUri = uri;
      return;
    }
    _applyWidgetUri(uri);
  }

  void _applyWidgetUri(Uri uri) {
    if (uri.host == 'open_water' || uri.path.contains('open_water')) {
      selectTab(2);
    } else if (uri.host == 'open_dashboard' ||
        uri.path.contains('open_dashboard')) {
      selectTab(0);
    }
  }

  void handleNotificationRoute(NotificationNavigationRoute route) {
    if (vaultLockVm.shouldBlockContent) {
      _pendingNotificationRoute = route;
      return;
    }
    _applyNotificationRoute(route);
  }

  void _applyNotificationRoute(NotificationNavigationRoute route) {
    switch (route.tab) {
      case NotificationTargetTab.today:
        selectTab(0);
      case NotificationTargetTab.meds:
        selectTab(1);
      case NotificationTargetTab.water:
        selectTab(2);
    }
  }

  void _onSettingsChanged() {
    if (settingsVm.hasLoaded) {
      vaultLockVm.syncBiometricSetting(settingsVm.settings);
    }
  }

  void _onVaultLockChanged() {
    final isBlocked = vaultLockVm.shouldBlockContent;
    if (_wasBlocked && !isBlocked) {
      final firstMount = !_hasMountedAuthenticatedShell;
      _hasMountedAuthenticatedShell = true;
      if (!firstMount) {
        reloadAll();
      }
      final pendingUri = _pendingWidgetUri;
      _pendingWidgetUri = null;
      if (pendingUri != null) {
        _applyWidgetUri(pendingUri);
      }
      final pendingRoute = _pendingNotificationRoute;
      _pendingNotificationRoute = null;
      if (pendingRoute != null) {
        _applyNotificationRoute(pendingRoute);
      }
      _safeNotify();
    } else if (_wasBlocked != isBlocked) {
      _safeNotify();
    }
    _wasBlocked = isBlocked;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(dependencies.partnerPushCoordinator.stop());
    _widgetSubscription?.cancel();
    _notificationNavSubscription?.cancel();
    vaultLockVm.removeListener(_onVaultLockChanged);
    settingsVm.removeListener(_onSettingsChanged);
    if (_ownsVaultLockVm) vaultLockVm.dispose();
    if (_ownsDashboardVm) dashboardVm.dispose();
    if (_ownsMedicineVm) medicineVm.dispose();
    if (_ownsWaterVm) waterVm.dispose();
    if (_ownsSettingsVm) settingsVm.dispose();
    super.dispose();
  }
}
