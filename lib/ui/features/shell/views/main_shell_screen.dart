import 'dart:async';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../core/platform/runtime_platform.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../../data/services/biometric_service.dart';
import '../../../../data/services/local_db_service.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../dashboard/views/dashboard_screen.dart';
import '../../medicine/view_models/medicine_view_model.dart';
import '../../medicine/views/medicine_locker_screen.dart';
import '../../water/view_models/water_view_model.dart';
import '../../water/views/water_hub_screen.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../../settings/views/settings_screen.dart';

class MainShellScreen extends StatefulWidget {
  final DashboardViewModel? dashboardVm;
  final MedicineViewModel? medicineVm;
  final WaterViewModel? waterVm;
  final SettingsViewModel? settingsVm;
  final AppDependencies? dependencies;
  final bool? initialBiometricLockEnabled;
  final VoidCallback? onVaultWiped;

  const MainShellScreen({
    super.key,
    this.dashboardVm,
    this.medicineVm,
    this.waterVm,
    this.settingsVm,
    this.dependencies,
    this.initialBiometricLockEnabled,
    this.onVaultWiped,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  bool _isVaultUnlocked = false;
  bool _isCheckingBiometricState = true;
  String? _authErrorMessage;
  StreamSubscription<Uri?>? _widgetSubscription;

  late final DashboardViewModel _dashboardVm;
  late final MedicineViewModel _medicineVm;
  late final WaterViewModel _waterVm;
  late final SettingsViewModel _settingsVm;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final deps = widget.dependencies;
    _dashboardVm = widget.dashboardVm ??
        DashboardViewModel(
          medRepo: deps?.medicineRepo,
          waterRepo: deps?.waterRepo,
          settingsRepo: deps?.settingsRepo,
          notificationService: deps?.notificationService,
          widgetSyncService: deps?.widgetSyncService,
        );
    _medicineVm = widget.medicineVm ??
        MedicineViewModel(
          medRepo: deps?.medicineRepo,
          notificationService: deps?.notificationService,
        );
    _waterVm = widget.waterVm ??
        WaterViewModel(
          waterRepo: deps?.waterRepo,
          settingsRepo: deps?.settingsRepo,
          scheduleService: deps?.scheduleService,
          notificationService: deps?.notificationService,
          widgetSyncService: deps?.widgetSyncService,
        );
    _settingsVm = widget.settingsVm ??
        SettingsViewModel(
          settingsRepo: deps?.settingsRepo,
          medRepo: deps?.medicineRepo,
          notificationService: deps?.notificationService,
          vibrationService: deps?.vibrationService,
          widgetSyncService: deps?.widgetSyncService,
        );

    _screens = [
      DashboardScreen(
        key: const PageStorageKey('dashboard_screen_tab'),
        viewModel: _dashboardVm,
        onNavigateToMeds: () => _onTabSelected(1),
        onNavigateToWater: () => _onTabSelected(2),
      ),
      MedicineLockerScreen(
        key: const PageStorageKey('medicine_screen_tab'),
        viewModel: _medicineVm,
      ),
      WaterHubScreen(
        key: const PageStorageKey('water_screen_tab'),
        viewModel: _waterVm,
      ),
      SettingsScreen(
        key: const PageStorageKey('settings_screen_tab'),
        viewModel: _settingsVm,
        dependencies: deps,
        onVaultRestored: _reloadAll,
        onVaultWiped: widget.onVaultWiped,
      ),
    ];

    final dbService = deps?.dbService ?? LocalDbService.instance;
    final bool? knownBiometricLock = widget.settingsVm != null
        ? widget.settingsVm!.settings.biometricLockEnabled
        : (widget.initialBiometricLockEnabled ??
            dbService.cachedSettings?.biometricLockEnabled);

    if (knownBiometricLock != null) {
      _isCheckingBiometricState = false;
      _isVaultUnlocked = !knownBiometricLock;
    } else {
      // Fail closed until settings load from SQLite.
      _isCheckingBiometricState = true;
      _isVaultUnlocked = false;
    }

    if (!RuntimePlatform.isTestEnvironment && RuntimePlatform.supportsHomeWidgets) {
      _widgetSubscription = HomeWidget.widgetClicked.listen(_handleWidgetUri);
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _settingsVm.loadSettings();
      if (!mounted) return;
      if (ThemeController.instance.themeMode == ThemeMode.system) {
        final modeStr = _settingsVm.settings.themeMode;
        if (modeStr == 'light') {
          ThemeController.instance.setMode(ThemeMode.light);
        } else if (modeStr == 'dark') {
          ThemeController.instance.setMode(ThemeMode.dark);
        }
      }
      final locked = _settingsVm.settings.biometricLockEnabled;
      setState(() {
        _isCheckingBiometricState = false;
        if (locked) {
          _isVaultUnlocked = false;
        } else {
          _isVaultUnlocked = true;
          _authErrorMessage = null;
        }
      });
      if (locked) {
        unawaited(_authenticateBiometrics());
      }
    });
  }

  void _handleWidgetUri(Uri? uri) {
    if (uri == null) return;
    if (uri.host == 'open_water' || uri.path.contains('open_water')) {
      _onTabSelected(2);
    } else if (uri.host == 'open_dashboard' || uri.path.contains('open_dashboard')) {
      _onTabSelected(0);
    }
  }

  @override
  void dispose() {
    _widgetSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (widget.dashboardVm == null) _dashboardVm.dispose();
    if (widget.medicineVm == null) _medicineVm.dispose();
    if (widget.waterVm == null) _waterVm.dispose();
    if (widget.settingsVm == null) _settingsVm.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Always refresh ViewModels on resume to pick up background widget or notification actions
      _reloadAll();

      // Check biometric lock on resume
      final biometrics = widget.dependencies?.biometricService ?? BiometricService.instance;
      if (_settingsVm.settings.biometricLockEnabled && !_isVaultUnlocked && !biometrics.isAuthenticating) {
        _authenticateBiometrics();
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final biometrics = widget.dependencies?.biometricService ?? BiometricService.instance;
      if (_settingsVm.settings.biometricLockEnabled && !biometrics.isAuthenticating) {
        setState(() {
          _isVaultUnlocked = false;
          _authErrorMessage = null;
        });
      }
    }
  }

  Future<void> _authenticateBiometrics() async {
    final biometrics = widget.dependencies?.biometricService ?? BiometricService.instance;
    final result = await biometrics.authenticateWithStatus(
      reason: 'unlock health records and dose logs',
    );
    if (!mounted) return;
    setState(() {
      if (result.success) {
        _isVaultUnlocked = true;
        _authErrorMessage = null;
      } else {
        _authErrorMessage = result.message;
      }
    });
  }

  void _reloadAll() {
    _dashboardVm.loadDashboard();
    _medicineVm.loadMedicines();
    _waterVm.loadWaterData();
    _settingsVm.loadSettings();
  }

  void _onTabSelected(int index) {
    setState(() => _currentIndex = index);
    if (index == 0) _dashboardVm.loadDashboard();
    if (index == 1) _medicineVm.loadMedicines();
    if (index == 2) _waterVm.loadWaterData();
    if (index == 3) _settingsVm.loadSettings();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ThemeController.instance, _settingsVm]),
      builder: (context, _) {
        final colors = AppColors.of(context);
        if (_isCheckingBiometricState) {
          return Scaffold(
            backgroundColor: colors.background,
            body: const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        // Biometric Security Screen Gate
        if (_settingsVm.settings.biometricLockEnabled && !_isVaultUnlocked) {
          return Scaffold(
            backgroundColor: colors.background,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.border),
                        ),
                        child: Icon(Icons.fingerprint, size: 32, color: colors.slateBlue),
                      ),
                      const SizedBox(height: 16),
                      Semantics(
                        header: true,
                        child: Text(
                          'vault locked',
                          style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'biometric authentication required to view prescription records and dose logs',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.slateBlue,
                          foregroundColor: colors.onPrimary,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onPressed: _authenticateBiometrics,
                        icon: const Icon(Icons.lock_open, size: 16),
                        label: Text(
                          'unlock vault',
                          style: AppTypography.mono(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.of(context).onPrimary,
                          ),
                        ),
                      ),
                      if (_authErrorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _authErrorMessage!,
                          textAlign: TextAlign.center,
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            color: AppColors.of(context).alertRed,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border(
                top: BorderSide(color: colors.border, width: 1),
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildNavItem(
                      index: 0,
                      label: 'today',
                      icon: Icons.calendar_today_outlined,
                      activeColor: colors.slateBlue,
                    ),
                    _buildNavItem(
                      index: 1,
                      label: 'meds',
                      icon: Icons.medication_outlined,
                      activeColor: colors.sage,
                    ),
                    _buildNavItem(
                      index: 2,
                      label: 'water',
                      icon: Icons.water_drop_outlined,
                      activeColor: colors.slateBlue,
                    ),
                    _buildNavItem(
                      index: 3,
                      label: 'settings',
                      icon: Icons.tune_outlined,
                      activeColor: colors.sage,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavItem({
    required int index,
    required String label,
    required IconData icon,
    required Color activeColor,
  }) {
    final isSelected = _currentIndex == index;
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableAnimations ? Duration.zero : const Duration(milliseconds: 200);

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '$label tab, ${index + 1} of 4',
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _onTabSelected(index),
            borderRadius: BorderRadius.circular(6),
            focusColor: colors.borderFocused.withValues(alpha: 0.25),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Ink(
                decoration: BoxDecoration(
                  color: isSelected
                      ? activeColor.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: AnimatedContainer(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedScale(
                        scale: isSelected && !disableAnimations ? 1.08 : 1.0,
                        duration: animDuration,
                        curve: Curves.easeOutBack,
                        child: Icon(
                          icon,
                          size: 20,
                          color: isSelected ? activeColor : colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      AnimatedDefaultTextStyle(
                        duration: animDuration,
                        curve: Curves.easeOutCubic,
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? activeColor : colors.textSecondary,
                        ),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
