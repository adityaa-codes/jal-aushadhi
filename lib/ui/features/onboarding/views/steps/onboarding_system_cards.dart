import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../view_models/onboarding_view_model.dart';

/// Card for requesting standard alarm notification permission in Onboarding Step 3.
class OnboardingNotificationPermissionCard extends StatelessWidget {
  final bool isGranted;
  final VoidCallback onRequestPermission;

  const OnboardingNotificationPermissionCard({
    super.key,
    required this.isGranted,
    required this.onRequestPermission,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isGranted ? colors.sage : colors.alertAmber,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      isGranted
                          ? Icons.check_circle_outline
                          : Icons.notifications_active_outlined,
                      size: 18,
                      color: isGranted ? colors.sage : colors.alertAmber,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'scheduled alarm notifications',
                        style: AppTypography.labelMono.copyWith(
                          color: colors.textTertiary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: (isGranted ? colors.sage : colors.alertAmber)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isGranted ? 'active' : 'pending',
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: isGranted ? colors.sage : colors.alertAmber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'required for delivering deterministic time-sensitive medication reminders and hourly hydration cadence notifications.',
            style: AppTypography.sans(
              fontSize: 12,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isGranted ? null : onRequestPermission,
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.slateBlue,
                foregroundColor: colors.onPrimary,
                disabledBackgroundColor: colors.surfaceElevated,
                disabledForegroundColor: colors.textTertiary,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              icon: Icon(
                isGranted ? Icons.done : Icons.lock_open,
                size: 16,
                color: isGranted ? colors.textTertiary : colors.onPrimary,
              ),
              label: Text(
                isGranted ? 'permission verified' : 'grant alarm permission',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isGranted ? colors.textTertiary : colors.onPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card explaining Android 14+ exact alarm scheduling and optional grant CTA.
class OnboardingExactAlarmCard extends StatelessWidget {
  final bool exactGranted;
  final VoidCallback onGrantExactAlarm;

  const OnboardingExactAlarmCard({
    super.key,
    required this.exactGranted,
    required this.onGrantExactAlarm,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: exactGranted ? colors.border : colors.alertAmber,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.alarm_on_outlined,
                      size: 18,
                      color: colors.slateBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'exact alarms (android 14+)',
                        style: AppTypography.labelMono.copyWith(
                          color: colors.textTertiary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: (exactGranted ? colors.sage : colors.alertAmber)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  exactGranted ? 'ready' : 'pending',
                  style: AppTypography.mono(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: exactGranted ? colors.sage : colors.alertAmber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Android 14 strictly guards exact alarm scheduling via AlarmManager. Jal-Aushadhi uses foreground alarms with audio attributes to bypass OEM battery-optimization and ensure zero missed doses during deep device Doze mode.',
            style: AppTypography.sans(
              fontSize: 12,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
          if (!exactGranted) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onGrantExactAlarm,
                style: outlinedFocusStyle(
                  colors: colors,
                  restBorderColor: colors.alertAmber,
                  foregroundColor: colors.alertAmber,
                  minimumSize: const Size(double.infinity, 48),
                ),
                child: Text(
                  'grant exact alarm access',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.alertAmber,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hardware biometric availability & authenticated lock toggle card in Onboarding Step 3.
class OnboardingBiometricLockCard extends StatelessWidget {
  final OnboardingViewModel viewModel;

  const OnboardingBiometricLockCard({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bioAvailable = viewModel.isBiometricAvailable;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: MergeSemantics(
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.slateBlue.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(Icons.fingerprint, size: 20, color: colors.slateBlue),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'biometric vault lock',
                    style: AppTypography.labelMono.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bioAvailable
                        ? 'require biometric scan / pin before opening prescription records'
                        : 'device biometric or screen-lock credentials not currently available',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 11.5,
                      color: colors.textSecondary,
                    ),
                  ),
                  if (viewModel.biometricLockError != null) ...[
                    const SizedBox(height: 6),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        viewModel.biometricLockError!,
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 11,
                          color: colors.alertRed,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            CompactSwitch(
              semanticLabel: 'biometric vault lock',
              value: viewModel.settings.biometricLockEnabled,
              activeThumbColor: colors.slateBlue,
              onChanged: (val) async {
                final ok = await viewModel.updateBiometricLock(val);
                if (!ok &&
                    context.mounted &&
                    viewModel.biometricLockError != null) {
                  AppFeedback.showToast(context, viewModel.biometricLockError!);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector between initializing an empty personal vault or demo clinical records.
class OnboardingVaultModeCard extends StatelessWidget {
  final bool isCleanSlate;
  final ValueChanged<bool> onSelectCleanSlate;

  const OnboardingVaultModeCard({
    super.key,
    required this.isCleanSlate,
    required this.onSelectCleanSlate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'vault initialization mode',
            style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
          ),
          const SizedBox(height: 4),
          Text(
            'select starting database state for your medical locker',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 12,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          _VaultModeOption(
            semanticLabel:
                'Clean vault, start fresh, recommended. Start with an empty, clean medical locker',
            title: 'clean vault (start fresh)',
            description:
                'start with an empty, clean medical locker ready for personal prescriptions.',
            badge: 'recommended',
            isSelected: isCleanSlate,
            onTap: () => onSelectCleanSlate(true),
          ),
          const SizedBox(height: 10),
          _VaultModeOption(
            semanticLabel:
                'Explore demo data. Pre-populates sample medications and adherence logs',
            title: 'explore demo data',
            description:
                'pre-populates sample medications (metformin, omega 3) and adherence logs to explore the interface.',
            isSelected: !isCleanSlate,
            onTap: () => onSelectCleanSlate(false),
          ),
        ],
      ),
    );
  }
}

class _VaultModeOption extends StatelessWidget {
  final String semanticLabel;
  final String title;
  final String description;
  final String? badge;
  final bool isSelected;
  final VoidCallback onTap;

  const _VaultModeOption({
    required this.semanticLabel,
    required this.title,
    required this.description,
    this.badge,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      selected: isSelected,
      child: FocusableSurface(
        semanticLabel: semanticLabel,
        semanticButton: false,
        semanticSelected: isSelected,
        shrinkWrap: false,
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? colors.slateBlueMuted : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected ? colors.slateBlue : colors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                size: 18,
                color: isSelected ? colors.slateBlue : colors.textTertiary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(
                          title,
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.sageMuted,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              badge!,
                              style: AppTypography.mono(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: colors.sage,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: AppTypography.sans(
                        fontSize: 11.5,
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
