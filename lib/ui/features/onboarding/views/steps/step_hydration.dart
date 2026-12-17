import 'package:flutter/material.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../view_models/onboarding_view_model.dart';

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

    final baseFromWeight = (weight * 35).round();
    final metabolicCalories = ((calories / 100) * 15).round();
    int activityBonus = 0;
    if (activity == 'moderate') activityBonus = 200;
    if (activity == 'intense') activityBonus = 450;
    final totalMetabolic = metabolicCalories + activityBonus;
    final computedTarget = viewModel.settings.computedDailyTargetMl;
    final effectiveTarget = viewModel.settings.effectiveDailyTargetMl;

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
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.slateBlue, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calculate_outlined, size: 16, color: colors.slateBlue),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'dynamic formula target',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: colors.slateBlue,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.slateBlueMuted,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${effectiveTarget}ml/day',
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.slateBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  '${weight.toStringAsFixed(1)}kg × 35ml + ${totalMetabolic}ml = ${computedTarget}ml/day',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'base: ${baseFromWeight}ml (35ml/kg) · metabolic: ${metabolicCalories}ml (15ml/100kcal) · activity bonus: +${activityBonus}ml',
                style: AppTypography.mono(fontSize: 10.5, color: colors.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _MetricRow(
          label: 'body weight (kg)',
          helper: 'baseline cellular turnover: 35ml/kg',
          child: StepperControl(
            itemLabel: 'body weight',
            valueText: '${weight.toStringAsFixed(1)} kg',
            accentColor: colors.slateBlue,
            onDecrement: () => viewModel.updateWeight((weight - 1.0).clamp(30.0, 200.0)),
            onIncrement: () => viewModel.updateWeight((weight + 1.0).clamp(30.0, 200.0)),
          ),
        ),
        const SizedBox(height: 14),
        Column(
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
            if (MediaQuery.textScalerOf(context).scale(1.0) > 1.35)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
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
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: CompactChip(
                      label: 'sedentary',
                      isSelected: activity == 'sedentary',
                      selectedColor: colors.slateBlue,
                      onTap: () => viewModel.updateActivity('sedentary'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: CompactChip(
                      label: 'moderate (+200ml)',
                      isSelected: activity == 'moderate',
                      selectedColor: colors.slateBlue,
                      onTap: () => viewModel.updateActivity('moderate'),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: CompactChip(
                      label: 'intense (+450ml)',
                      isSelected: activity == 'intense',
                      selectedColor: colors.slateBlue,
                      onTap: () => viewModel.updateActivity('intense'),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 14),
        _MetricRow(
          label: 'daily calorie burn (kcal)',
          helper: 'metabolic water generation: 15ml per 100kcal',
          child: StepperControl(
            itemLabel: 'daily calories',
            valueText: '$calories kcal',
            accentColor: colors.slateBlue,
            onDecrement: () => viewModel.updateCalorie((calories - 50).clamp(1000, 5000)),
            onIncrement: () => viewModel.updateCalorie((calories + 50).clamp(1000, 5000)),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'custom target override',
                          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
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
                        style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
                      ),
                      StepperControl(
                        itemLabel: 'manual water target',
                        valueText: '${viewModel.settings.customTargetWaterMl ?? computedTarget} ml',
                        accentColor: colors.sage,
                        onDecrement: () {
                          final cur = viewModel.settings.customTargetWaterMl ?? computedTarget;
                          viewModel.updateCustomTarget(
                            (cur - 50).clamp(
                              UserSettings.minDailyTargetMl,
                              UserSettings.maxDailyTargetMl,
                            ),
                          );
                        },
                        onIncrement: () {
                          final cur = viewModel.settings.customTargetWaterMl ?? computedTarget;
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
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String helper;
  final Widget child;

  const _MetricRow({
    required this.label,
    required this.helper,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 2),
        Text(
          helper,
          style: AppTypography.bodySmall.copyWith(
            fontSize: 11.5,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: textScale > 1.3
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 10), child],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: info),
                const SizedBox(width: 8),
                child,
              ],
            ),
    );
  }
}
