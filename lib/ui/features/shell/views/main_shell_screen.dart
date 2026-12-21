import 'package:material_ui/material_ui.dart';
import '../../../../core/di/app_dependencies.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/vibration_scope.dart';
import '../../dashboard/view_models/dashboard_view_model.dart';
import '../../dashboard/views/dashboard_screen.dart';
import '../../medicine/view_models/medicine_view_model.dart';
import '../../medicine/views/medicine_locker_screen.dart';
import '../../partner/view_models/partner_view_model.dart';
import '../../partner/views/partner_detail_screen.dart';
import '../../partner/views/widgets/partner_context_banner.dart';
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
        onNavigateToMeds: () => _shellVm.selectTab(1),
        onNavigateToWater: () => _shellVm.selectTab(2),
      ),
      MedicineLockerScreen(
        key: const PageStorageKey('medicine_screen_tab'),
        viewModel: _shellVm.medicineVm,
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
      }
    });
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
          _shellVm.dependencies.themeController,
          _shellVm,
          _shellVm.settingsVm,
          _shellVm.vaultLockVm,
          _partnerVm,
        ]),
        builder: (context, _) {
          final colors = AppColors.of(context);
          final shellNavigator = _shellVm.hasMountedAuthenticatedShell
              ? NavigatorPopHandler(
                  onPopWithResult: (Object? _) {
                    _shellNavigatorKey.currentState?.maybePop();
                  },
                  child: Navigator(
                    key: _shellNavigatorKey,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => _buildShellScaffold(colors),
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

  Widget _buildShellScaffold(AppColorTokens colors) {
    return Scaffold(
      body: Column(
        children: [
          if (_partnerVm.activeIncomingLinks.isNotEmpty && _shellVm.currentIndex < 3)
            SafeArea(
              bottom: false,
              child: PartnerContextBanner(
                controller: _partnerVm.contextController,
                activeIncomingLinks: _partnerVm.activeIncomingLinks,
                onOpenPartnerDetail: () {
                  final active = _partnerVm.contextController.activePartner;
                  if (active == null) return;
                  _shellNavigatorKey.currentState?.push(
                    MaterialPageRoute<void>(
                      builder: (_) => PartnerDetailScreen(
                        viewModel: _partnerVm,
                        link: active,
                      ),
                    ),
                  );
                },
              ),
            ),
          Expanded(
            child: FocusTraversalGroup(
              child: IndexedStack(
                index: _shellVm.currentIndex,
                children: _screens,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: FocusTraversalGroup(
        child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(top: BorderSide(color: colors.border, width: 1)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ShellNavItem(
                  index: 0,
                  label: 'today',
                  icon: Icons.calendar_today_outlined,
                  activeColor: colors.slateBlue,
                  isSelected: _shellVm.currentIndex == 0,
                  onTap: () => _shellVm.selectTab(0),
                ),
                _ShellNavItem(
                  index: 1,
                  label: 'meds',
                  icon: Icons.medication_outlined,
                  activeColor: colors.sage,
                  isSelected: _shellVm.currentIndex == 1,
                  onTap: () => _shellVm.selectTab(1),
                ),
                _ShellNavItem(
                  index: 2,
                  label: 'water',
                  icon: Icons.water_drop_outlined,
                  activeColor: colors.slateBlue,
                  isSelected: _shellVm.currentIndex == 2,
                  onTap: () => _shellVm.selectTab(2),
                ),
                _ShellNavItem(
                  index: 3,
                  label: 'settings',
                  icon: Icons.tune_outlined,
                  activeColor: colors.sage,
                  isSelected: _shellVm.currentIndex == 3,
                  onTap: () => _shellVm.selectTab(3),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _ShellNavItem extends StatelessWidget {
  final int index;
  final String label;
  final IconData icon;
  final Color activeColor;
  final bool isSelected;
  final VoidCallback onTap;

  const _ShellNavItem({
    required this.index,
    required this.label,
    required this.icon,
    required this.activeColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 200);

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return Expanded(
      child: FocusableSurface(
        shrinkWrap: false,
        semanticLabel: '$label tab, ${index + 1} of 4',
        semanticSelected: isSelected,
        borderRadius: BorderRadius.circular(6),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        onTap: onTap,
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
                  maxLines: textScale > 1.35 ? 2 : 1,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
