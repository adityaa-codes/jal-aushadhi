import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../../data/services/biometric_service.dart';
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

  const MainShellScreen({
    super.key,
    this.dashboardVm,
    this.medicineVm,
    this.waterVm,
    this.settingsVm,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  DateTime _lastActiveDate = DateTime.now();
  bool _isVaultUnlocked = true;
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

    _dashboardVm = widget.dashboardVm ?? DashboardViewModel();
    _medicineVm = widget.medicineVm ?? MedicineViewModel();
    _waterVm = widget.waterVm ?? WaterViewModel();
    _settingsVm = widget.settingsVm ?? SettingsViewModel();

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
        onVaultRestored: _reloadAll,
      ),
    ];

    if (_settingsVm.settings.biometricLockEnabled) {
      _isVaultUnlocked = false;
    }

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      _widgetSubscription = HomeWidget.widgetClicked.listen(_handleWidgetUri);
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_handleWidgetUri);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _settingsVm.loadSettings();
      if (_settingsVm.settings.biometricLockEnabled) {
        if (mounted) setState(() => _isVaultUnlocked = false);
        _authenticateBiometrics();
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
      final now = DateTime.now();
      // Detect midnight date rollover
      if (now.day != _lastActiveDate.day ||
          now.month != _lastActiveDate.month ||
          now.year != _lastActiveDate.year) {
        _lastActiveDate = now;
        _reloadAll();
      }

      // Check biometric lock on resume
      if (_settingsVm.settings.biometricLockEnabled && !_isVaultUnlocked && !BiometricService.instance.isAuthenticating) {
        _authenticateBiometrics();
      }
    } else if (state == AppLifecycleState.paused) {
      if (_settingsVm.settings.biometricLockEnabled && !BiometricService.instance.isAuthenticating) {
        setState(() => _isVaultUnlocked = false);
      }
    }
  }

  Future<void> _authenticateBiometrics() async {
    final ok = await BiometricService.instance.authenticate(
      reason: 'unlock health records and dose logs',
    );
    if (mounted && ok) {
      setState(() => _isVaultUnlocked = true);
    }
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
        // Biometric Security Screen Gate
        if (_settingsVm.settings.biometricLockEnabled && !_isVaultUnlocked) {
          return Scaffold(
            backgroundColor: AppColors.background,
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
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Icon(Icons.fingerprint, size: 32, color: AppColors.slateBlue),
                      ),
                      const SizedBox(height: 16),
                      Text('vault locked', style: AppTypography.headlineMedium),
                      const SizedBox(height: 6),
                      Text(
                        'biometric authentication required to view prescription records and dose logs',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.slateBlue,
                          foregroundColor: AppColors.onPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onPressed: _authenticateBiometrics,
                        icon: const Icon(Icons.lock_open, size: 16),
                        label: Text(
                          'unlock vault',
                          style: AppTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Scaffold(
          body: AnimatedSwitcher(
            duration: ThemeController.isRunningInTest ? Duration.zero : const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.0, 0.015),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(_currentIndex),
              child: _screens[_currentIndex],
            ),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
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
                      activeColor: AppColors.slateBlue,
                    ),
                    _buildNavItem(
                      index: 1,
                      label: 'meds',
                      icon: Icons.medication_outlined,
                      activeColor: AppColors.sage,
                    ),
                    _buildNavItem(
                      index: 2,
                      label: 'water',
                      icon: Icons.water_drop_outlined,
                      activeColor: AppColors.slateBlue,
                    ),
                    _buildNavItem(
                      index: 3,
                      label: 'settings',
                      icon: Icons.tune_outlined,
                      activeColor: AppColors.sage,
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

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label tab, ${index + 1} of 4',
      child: InkWell(
        onTap: () => _onTabSelected(index),
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: isSelected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Icon(
                  icon,
                  size: 20,
                  color: isSelected ? activeColor : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? activeColor : AppColors.textSecondary,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
