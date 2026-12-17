import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/onboarding_view_model.dart';

/// Step 3: Alarm permission readiness, Android exact alarm check, biometric lock, and vault seed mode.
class OnboardingStepSystem extends StatelessWidget {
  final OnboardingViewModel viewModel;

  const OnboardingStepSystem({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final exactGranted = viewModel.canScheduleExactAlarms;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            'system readiness & permissions',
            style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'verifies alarm execution pipelines, biometric authentication, and initial vault provisioning mode.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: viewModel.isNotificationGranted ? colors.sage : colors.alertAmber,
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
                          viewModel.isNotificationGranted
                              ? Icons.check_circle_outline
                              : Icons.notifications_active_outlined,
                          size: 18,
                          color: viewModel.isNotificationGranted
                              ? colors.sage
                              : colors.alertAmber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'scheduled alarm notifications',
                            style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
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
                      color: (viewModel.isNotificationGranted ? colors.sage : colors.alertAmber)
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      viewModel.isNotificationGranted ? 'active' : 'pending',
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: viewModel.isNotificationGranted
                            ? colors.sage
                            : colors.alertAmber,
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
                  onPressed: viewModel.isNotificationGranted
                      ? null
                      : () => viewModel.requestNotificationPermission(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    disabledBackgroundColor: colors.surfaceElevated,
                    disabledForegroundColor: colors.textTertiary,
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  icon: Icon(
                    viewModel.isNotificationGranted ? Icons.done : Icons.lock_open,
                    size: 16,
                    color: viewModel.isNotificationGranted
                        ? colors.textTertiary
                        : colors.onPrimary,
                  ),
                  label: Text(
                    viewModel.isNotificationGranted
                        ? 'permission verified'
                        : 'grant alarm permission',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: viewModel.isNotificationGranted
                          ? colors.textTertiary
                          : colors.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: exactGranted ? colors.border : colors.alertAmber),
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
                        Icon(Icons.alarm_on_outlined, size: 18, color: colors.slateBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'exact alarms (android 14+)',
                            style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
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
                    onPressed: () => viewModel.requestExactAlarmPermission(),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colors.alertAmber),
                      foregroundColor: colors.alertAmber,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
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
                      style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'require biometric scan / pin before opening prescription records',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 11.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              CompactSwitch(
                semanticLabel: 'biometric vault lock',
                value: viewModel.settings.biometricLockEnabled,
                activeThumbColor: colors.slateBlue,
                onChanged: (val) => viewModel.updateBiometricLock(val),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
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
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: viewModel.isCleanSlate,
                selected: viewModel.isCleanSlate,
                child: TactilePressable(
                  semanticLabel:
                      'Clean vault, start fresh, recommended. Start with an empty, clean medical locker',
                  onTap: () => viewModel.setCleanSlate(true),
                  scaleFactor: 0.98,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: viewModel.isCleanSlate
                          ? colors.slateBlueMuted
                          : colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: viewModel.isCleanSlate ? colors.slateBlue : colors.border,
                        width: viewModel.isCleanSlate ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          viewModel.isCleanSlate
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          size: 18,
                          color: viewModel.isCleanSlate ? colors.slateBlue : colors.textTertiary,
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
                                    'clean vault (start fresh)',
                                    style: AppTypography.mono(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: colors.sageMuted,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      'recommended',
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
                                'start with an empty, clean medical locker ready for personal prescriptions.',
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
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                inMutuallyExclusiveGroup: true,
                checked: !viewModel.isCleanSlate,
                selected: !viewModel.isCleanSlate,
                child: TactilePressable(
                  semanticLabel:
                      'Explore demo data. Pre-populates sample medications and adherence logs',
                  onTap: () => viewModel.setCleanSlate(false),
                  scaleFactor: 0.98,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: !viewModel.isCleanSlate
                          ? colors.slateBlueMuted
                          : colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: !viewModel.isCleanSlate ? colors.slateBlue : colors.border,
                      width: !viewModel.isCleanSlate ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        !viewModel.isCleanSlate
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 18,
                        color: !viewModel.isCleanSlate ? colors.slateBlue : colors.textTertiary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'explore demo data',
                              style: AppTypography.mono(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'pre-populates sample medications (metformin, omega 3) and adherence logs to explore the interface.',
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
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
