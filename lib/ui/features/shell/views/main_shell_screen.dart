import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../../domain/models/medicine.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/vibration_scope.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../dashboard/views/dashboard_screen.dart';
import '../../medicine/view_models/medicine_view_model.dart';
import '../../medicine/views/medicine_detail_screen.dart';
import '../../medicine/views/medicine_locker_screen.dart';
import '../../partner/view_models/partner_view_model.dart';
import '../../settings/view_models/settings_view_model.dart';
import '../../settings/views/settings_screen.dart';
import '../../water/view_models/water_view_model.dart';
import '../../water/views/water_hub_screen.dart';
import '../view_models/shell_view_model.dart';
import '../view_models/vault_lock_view_model.dart';
import 'vault_lock_gate_view.dart';

class MainShellScreen extends StatefulWidget {
  final DashboardViewModel? dashboardVm;
  final MedicineViewModel? medicineVm;
  final WaterViewModel? waterVm;
  final SettingsViewModel? settingsVm;
  final VaultLockViewModel? vaultLockVm;
  final bool renderLockGate;
  final AppDependencies? dependencies;
  final bool? initialBiometricLockEnabled;
  final VoidCallback? onVaultWiped;

  const MainShellScreen({
    super.key,
    this.dashboardVm,
    this.medicineVm,
    this.waterVm,
    this.settingsVm,
    this.vaultLockVm,
    this.renderLockGate = true,
    this.dependencies,
    this.initialBiometricLockEnabled,
    this.onVaultWiped,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _shellNavigatorKey =
      GlobalKey<NavigatorState>();

  late final ShellViewModel _shellVm;
  late final PartnerViewModel _partnerVm;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final deps = widget.dependencies ?? AppDependencies.legacyBridge();
    _shellVm = ShellViewModel(
      dependencies: deps,
      dashboardVm: widget.dashboardVm,
      medicineVm: widget.medicineVm,
      waterVm: widget.waterVm,
      settingsVm: widget.settingsVm,
      vaultLockVm: widget.vaultLockVm,
      initialBiometricLockEnabled: widget.initialBiometricLockEnabled,
      onVaultWiped: widget.onVaultWiped,
    );
    _partnerVm = PartnerViewModel(dependencies: deps);

    _screens = [
      DashboardScreen(
        key: const PageStorageKey('dashboard_screen_tab'),
        viewModel: _shellVm.dashboardVm,
        partnerVm: _partnerVm,
        onNavigateToMeds: () => _shellVm.selectTab(1),
        onNavigateToWater: () => _shellVm.selectTab(2),
        onOpenMedicineDetail: _openMedicineDetail,
      ),
      MedicineLockerScreen(
        key: const PageStorageKey('medicine_screen_tab'),
        viewModel: _shellVm.medicineVm,
        settingsVm: _shellVm.settingsVm,
      ),
      WaterHubScreen(
        key: const PageStorageKey('water_screen_tab'),
        viewModel: _shellVm.waterVm,
      ),
      SettingsScreen(
        key: const PageStorageKey('settings_screen_tab'),
        viewModel: _shellVm.settingsVm,
        dependencies: deps,
        partnerVm: _partnerVm,
        onVaultRestored: _shellVm.reloadAll,
        onVaultWiped: widget.onVaultWiped,
      ),
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _shellVm.initializeAfterFirstFrame();
        _partnerVm.loadLocalState();
      }
    });
  }

  Future<void> _openMedicineDetail(Medicine med) async {
    final nav = _shellNavigatorKey.currentState;
    if (nav == null) return;
    await nav.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MedicineDetailScreen(
          medicine: med,
          viewModel: _shellVm.medicineVm,
          userSettings: _shellVm.settingsVm.settings,
        ),
      ),
    );
    if (mounted) {
      await _shellVm.dashboardVm.loadDashboard();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _partnerVm.dispose();
    _shellVm.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _partnerVm.contextController.handleLifecycleState(state);
    _shellVm.handleLifecycleState(state);
  }

  @override
  Widget build(BuildContext context) {
    return VibrationScope(
      vibrationService: _shellVm.dependencies.vibrationService,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _shellVm.vaultLockVm,
          _shellVm.settingsVm,
        ]),
        builder: (context, _) {
          final shellNavigator = _shellVm.hasMountedAuthenticatedShell
              ? NavigatorPopHandler(
                  onPopWithResult: (Object? _) {
                    _shellNavigatorKey.currentState?.maybePop();
                  },
                  child: Navigator(
                    key: _shellNavigatorKey,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => _buildShellScaffold(),
                    ),
                  ),
                )
              : const SizedBox.shrink();

          if (!widget.renderLockGate) {
            final unlocked = _shellVm.isUnlocked;
            return Visibility(
              visible: unlocked,
              maintainState: true,
              child: ExcludeSemantics(
                excluding: !unlocked,
                child: AbsorbPointer(
                  absorbing: !unlocked,
                  child: shellNavigator,
                ),
              ),
            );
          }

          return VaultLockGateView(
            viewModel: _shellVm.vaultLockVm,
            child: shellNavigator,
          );
        },
      ),
    );
  }

  Widget _buildShellScaffold() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _shellVm.dependencies.themeController,
        _shellVm,
      ]),
      builder: (context, _) {
        final colors = AppColors.of(context);
        final currentIndex = _shellVm.currentIndex;
        final activeTabColor = switch (currentIndex) {
          1 || 3 => colors.sage,
          _ => colors.slateBlue,
        };
        final tabDuration = AppMotion.durationOf(
          context,
          AppMotion.tabTransition,
        );

        return Scaffold(
          body: FocusTraversalGroup(
            child: IndexedStack(
              index: currentIndex,
              children: _screens,
            ),
          ),
          bottomNavigationBar: FocusTraversalGroup(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(
                  top: BorderSide(
                    color: colors.textPrimary.withValues(alpha: 0.06),
                    width: 1,
                  ),
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final tabWidth = constraints.maxWidth / 4;
                      return Stack(
                        children: [
                          AnimatedPositioned(
                            duration: tabDuration,
                            curve: AppMotion.curve,
                            left: tabWidth * currentIndex,
                            top: 0,
                            bottom: 0,
                            width: tabWidth,
                            child: IgnorePointer(
                              child: AnimatedContainer(
                                duration: tabDuration,
                                curve: AppMotion.curve,
                                decoration: BoxDecoration(
                                  color: activeTabColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              _ShellNavItem(
                                index: 0,
                                label: 'today',
                                icon: Icons.today_outlined,
                                selectedIcon: Icons.today_rounded,
                                activeColor: colors.slateBlue,
                                isSelected: currentIndex == 0,
                                onTap: () => _shellVm.selectTab(0),
                              ),
                              _ShellNavItem(
                                index: 1,
                                label: 'meds',
                                icon: Icons.medication_outlined,
                                selectedIcon: Icons.medication_rounded,
                                activeColor: colors.sage,
                                isSelected: currentIndex == 1,
                                onTap: () => _shellVm.selectTab(1),
                              ),
                              _ShellNavItem(
                                index: 2,
                                label: 'water',
                                icon: Icons.water_drop_outlined,
                                selectedIcon: Icons.water_drop_rounded,
                                activeColor: colors.slateBlue,
                                isSelected: currentIndex == 2,
                                onTap: () => _shellVm.selectTab(2),
                              ),
                              _ShellNavItem(
                                index: 3,
                                label: 'settings',
                                icon: Icons.tune_outlined,
                                selectedIcon: Icons.tune_rounded,
                                activeColor: colors.sage,
                                isSelected: currentIndex == 3,
                                onTap: () => _shellVm.selectTab(3),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ShellNavItem extends StatelessWidget {
  final int index;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Color activeColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _ShellNavItem({
    required this.index,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.activeColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLargeText = AppMotion.isLargeText(context);
    final fgColor = isSelected ? activeColor : colors.textSecondary;

    return Expanded(
      child: FocusableSurface(
        shrinkWrap: false,
        haptic: SurfaceHaptic.selection,
        semanticLabel: '$label tab, ${index + 1} of 4',
        semanticSelected: isSelected,
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? selectedIcon : icon,
                size: 20,
                color: fgColor,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: isLargeText ? 2 : 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
