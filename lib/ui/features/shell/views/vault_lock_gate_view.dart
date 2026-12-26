import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../view_models/vault_lock_view_model.dart';

/// Enforces fail-closed vault visibility, calm biometric unlock UI, and unavailable-hardware recovery.
class VaultLockGateView extends StatefulWidget {
  final VaultLockViewModel viewModel;
  final Widget child;

  const VaultLockGateView({
    super.key,
    required this.viewModel,
    required this.child,
  });

  @override
  State<VaultLockGateView> createState() => _VaultLockGateViewState();
}

class _VaultLockGateViewState extends State<VaultLockGateView> {
  bool _confirmingReset = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final isUnlocked = vm.isUnlocked;
        if (isUnlocked && _confirmingReset) {
          _confirmingReset = false;
        }

        final colors = AppColors.of(context);
        return PopScope(
          canPop: isUnlocked,
          child: Stack(
            children: [
              Visibility(
                visible: isUnlocked,
                maintainState: true,
                child: ExcludeSemantics(
                  excluding: !isUnlocked,
                  child: AbsorbPointer(
                    absorbing: !isUnlocked,
                    child: widget.child,
                  ),
                ),
              ),
              if (vm.isGateActive && (vm.isCheckingLockState || vm.isResetCompleted))
                Positioned.fill(
                  child: Scaffold(
                    backgroundColor: colors.background,
                    body: const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        semanticsLabel: 'checking app lock',
                      ),
                    ),
                  ),
                )
              else if (vm.shouldBlockContent)
                Positioned.fill(
                  child: _buildLockedScaffold(context, vm, colors),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLockedScaffold(
    BuildContext context,
    VaultLockViewModel vm,
    AppColorTokens colors,
  ) {
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTileBadge(
                  icon: Icons.fingerprint_rounded,
                  color: colors.slateBlue,
                  backgroundColor: colors.slateBlueMuted,
                  size: 64,
                  iconSize: 32,
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: Text(
                    'app locked',
                    style: AppTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'unlock to view your medicines, water log, and reminders',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    minimumSize: const Size(140, 42),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: vm.isResettingVault ? null : vm.authenticate,
                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                  label: Text(
                    'unlock app',
                    style: AppTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
                if (vm.authErrorMessage != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      vm.authErrorMessage!.toLowerCase(),
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        color: colors.alertRed,
                      ),
                    ),
                  ),
                ],
                if (vm.isBiometricUnavailable) ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'turn on a phone pin or biometric in system settings, then tap unlock app, or erase local data to start fresh.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySmall.copyWith(
                            color: colors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!_confirmingReset)
                          OutlinedButton(
                            style: outlinedFocusStyle(
                              colors: colors,
                              restBorderColor: colors.alertRed.withValues(alpha: 0.45),
                              foregroundColor: colors.alertRed,
                            ),
                            onPressed: vm.isResettingVault
                                ? null
                                : () => setState(() => _confirmingReset = true),
                            child: Text(
                              'reset local data',
                              style: AppTypography.sans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colors.alertRed,
                              ),
                            ),
                          )
                        else ...[
                          Text(
                            'this permanently deletes all medicines, dose logs, water history, and settings from this phone.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              color: colors.alertRed,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.alertRed,
                                  foregroundColor: colors.onPrimary,
                                  elevation: 0,
                                  minimumSize: const Size(48, 40),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onPressed: vm.isResettingVault
                                    ? null
                                    : vm.resetLocalVault,
                                child: Text(
                                  vm.isResettingVault
                                      ? 'resetting...'
                                      : 'confirm reset',
                                  style: AppTypography.sans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 40),
                                ),
                                onPressed: vm.isResettingVault
                                    ? null
                                    : () => setState(
                                        () => _confirmingReset = false,
                                      ),
                                child: Text(
                                  'cancel',
                                  style: AppTypography.sans(
                                    fontSize: 12.5,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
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
}
