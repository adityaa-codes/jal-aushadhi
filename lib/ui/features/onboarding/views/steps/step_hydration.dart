import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/domain_bounds.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../view_models/onboarding_view_model.dart';
import 'onboarding_hydration_widgets.dart';

/// Step 1: Body mass, calorie expenditure, activity profile, and optional custom target override.
class OnboardingStepHydration extends StatelessWidget {
  final OnboardingViewModel viewModel;
  final bool isCustomTargetEnabled;
  final ValueChanged<bool> onCustomTargetToggled;

  const OnboardingStepHydration({
    super.key,
    required this.viewModel,
    required this.isCustomTargetEnabled,
    required this.onCustomTargetToggled,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final weight = viewModel.settings.bodyWeightKg;
    final calories = viewModel.settings.calorieTarget;
    final activity = viewModel.settings.activityLevel;
    final computedTarget = viewModel.settings.computedDailyTargetMl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(
            'biometric hydration baseline',
            style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'calibrates real-time fluid intake target using body mass turnover and metabolic caloric expenditure.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        OnboardingHydrationPreviewCard(settings: viewModel.settings),
        const SizedBox(height: 16),
        OnboardingMetricRow(
          label: 'body weight (kg)',
          helper: 'baseline cellular turnover: 35ml/kg',
          child: StepperControl(
            itemLabel: 'body weight',
            valueText: '${weight.toStringAsFixed(1)} kg',
            accentColor: colors.slateBlue,
            onDecrement: weight > DomainBounds.minBodyWeightKg
                ? () => viewModel.updateWeight(
                      (weight - 1.0).clamp(
                        DomainBounds.minBodyWeightKg,
                        DomainBounds.maxBodyWeightKg,
                      ),
                    )
                : null,
            onIncrement: weight < DomainBounds.maxBodyWeightKg
                ? () => viewModel.updateWeight(
                      (weight + 1.0).clamp(
                        DomainBounds.minBodyWeightKg,
                        DomainBounds.maxBodyWeightKg,
                      ),
                    )
                : null,
          ),
        ),
        const SizedBox(height: 14),
        _buildActivitySelector(context, colors, activity),
        const SizedBox(height: 14),
        OnboardingMetricRow(
          label: 'daily calorie burn (kcal)',
          helper: 'metabolic water generation: 15ml per 100kcal',
          child: StepperControl(
            itemLabel: 'daily calories',
            valueText: '$calories kcal',
            accentColor: colors.slateBlue,
            onDecrement: calories > DomainBounds.minCalorieTarget
                ? () => viewModel.updateCalorie(
                      (calories - 50).clamp(
                        DomainBounds.minCalorieTarget,
                        DomainBounds.maxCalorieTarget,
                      ),
                    )
                : null,
            onIncrement: calories < DomainBounds.maxCalorieTarget
                ? () => viewModel.updateCalorie(
                      (calories + 50).clamp(
                        DomainBounds.minCalorieTarget,
                        DomainBounds.maxCalorieTarget,
                      ),
                    )
                : null,
          ),
        ),
        const SizedBox(height: 16),
        _buildCustomOverrideCard(colors, computedTarget),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildActivitySelector(
    BuildContext context,
    AppColorTokens colors,
    String activity,
  ) {
    final chips = [
      CompactChip(
        label: 'sedentary',
        isSelected: activity == 'sedentary',
        selectedColor: colors.slateBlue,
        onTap: () => viewModel.updateActivity('sedentary'),
      ),
      CompactChip(
        label: 'moderate (+200ml)',
        isSelected: activity == 'moderate',
        selectedColor: colors.slateBlue,
        onTap: () => viewModel.updateActivity('moderate'),
      ),
      CompactChip(
        label: 'intense (+450ml)',
        isSelected: activity == 'intense',
        selectedColor: colors.slateBlue,
        onTap: () => viewModel.updateActivity('intense'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'physical activity profile',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 3),
        Text(
          'thermoregulatory sweating and respiration compensations',
          style: AppTypography.bodySmall.copyWith(
            fontSize: 12,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: chips),
      ],
    );
  }

  Widget _buildCustomOverrideCard(AppColorTokens colors, int computedTarget) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'custom target override',
                        style: AppTypography.labelMono.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                      Text(
                        'override clinical formula with clinician prescribed volume',
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 11.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'custom target override',
                  value: isCustomTargetEnabled,
                  activeThumbColor: colors.slateBlue,
                  onChanged: onCustomTargetToggled,
                ),
              ],
            ),
          ),
          if (isCustomTargetEnabled) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Text(
                    'manual target:',
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                  StepperControl(
                    itemLabel: 'manual water target',
                    valueText:
                        '${viewModel.settings.customTargetWaterMl ?? computedTarget} ml',
                    accentColor: colors.sage,
                    onDecrement: () {
                      final cur =
                          viewModel.settings.customTargetWaterMl ?? computedTarget;
                      viewModel.updateCustomTarget(
                        (cur - 50).clamp(
                          UserSettings.minDailyTargetMl,
                          UserSettings.maxDailyTargetMl,
                        ),
                      );
                    },
                    onIncrement: () {
                      final cur =
                          viewModel.settings.customTargetWaterMl ?? computedTarget;
                      viewModel.updateCustomTarget(
                        (cur + 50).clamp(
                          UserSettings.minDailyTargetMl,
                          UserSettings.maxDailyTargetMl,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
