import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../view_models/vault_lock_view_model.dart';

/// Enforces fail-closed vault visibility, biometric unlock UI, and unavailable-hardware recovery.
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
                        semanticsLabel: 'Checking vault lock status',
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
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(
                    Icons.fingerprint,
                    size: 32,
                    color: colors.slateBlue,
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  header: true,
                  child: Text(
                    'vault locked',
                    style: AppTypography.headlineMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'biometric authentication required to view prescription records and dose logs',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  onPressed: vm.isResettingVault ? null : vm.authenticate,
                  icon: const Icon(Icons.lock_open, size: 16),
                  label: Text(
                    'unlock vault',
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
                if (vm.authErrorMessage != null) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      vm.authErrorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTypography.mono(
                        fontSize: 11.5,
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
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      children: [
                        Text(
                          're-enable a device pin, pattern, or biometric in system settings and tap unlock vault, or reset the local vault to start fresh.',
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
                              restBorderColor: colors.alertRed,
                              foregroundColor: colors.alertRed,
                            ),
                            onPressed: vm.isResettingVault
                                ? null
                                : () => setState(() => _confirmingReset = true),
                            child: Text(
                              'reset local vault',
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colors.alertRed,
                              ),
                            ),
                          )
                        else ...[
                          Text(
                            'this permanently erases all medicines, dose logs, water history, and settings from this device.',
                            textAlign: TextAlign.center,
                            style: AppTypography.mono(
                              fontSize: 11.5,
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
                                  minimumSize: const Size(48, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                onPressed: vm.isResettingVault
                                    ? null
                                    : vm.resetLocalVault,
                                child: Text(
                                  vm.isResettingVault
                                      ? 'resetting...'
                                      : 'confirm reset vault',
                                  style: AppTypography.mono(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                ),
                                onPressed: vm.isResettingVault
                                    ? null
                                    : () => setState(
                                        () => _confirmingReset = false,
                                      ),
                                child: Text(
                                  'cancel',
                                  style: AppTypography.mono(
                                    fontSize: 12,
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
