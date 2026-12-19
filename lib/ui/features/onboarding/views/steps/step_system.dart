import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/onboarding_view_model.dart';
import 'onboarding_system_cards.dart';

/// Step 3: Alarm permission readiness, Android exact alarm check, biometric lock, and vault seed mode.
class OnboardingStepSystem extends StatelessWidget {
  final OnboardingViewModel viewModel;

  const OnboardingStepSystem({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            'system readiness & permissions',
            style: AppTypography.headlineMedium.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'verifies alarm execution pipelines, biometric authentication, and initial vault provisioning mode.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        OnboardingNotificationPermissionCard(
          isGranted: viewModel.isNotificationGranted,
          onRequestPermission: () => viewModel.requestNotificationPermission(),
        ),
        const SizedBox(height: 14),
        OnboardingExactAlarmCard(
          exactGranted: viewModel.canScheduleExactAlarms,
          onGrantExactAlarm: () => viewModel.requestExactAlarmPermission(),
        ),
        const SizedBox(height: 14),
        OnboardingBiometricLockCard(viewModel: viewModel),
        const SizedBox(height: 14),
        OnboardingVaultModeCard(
          isCleanSlate: viewModel.isCleanSlate,
          onSelectCleanSlate: viewModel.setCleanSlate,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
