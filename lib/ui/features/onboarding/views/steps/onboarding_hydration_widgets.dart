import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Shared dynamic hydration target formula breakdown card for Onboarding Step 1.
class OnboardingHydrationPreviewCard extends StatelessWidget {
  final UserSettings settings;

  const OnboardingHydrationPreviewCard({
    super.key,
    required this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final weight = settings.bodyWeightKg;
    final calories = settings.calorieTarget;
    final activity = settings.activityLevel;

    final baseFromWeight = (weight * 35).round();
    final metabolicCalories = ((calories / 100) * 15).round();
    final activityBonus = switch (activity) {
      'moderate' => 200,
      'intense' => 450,
      _ => 0,
    };
    final computedTarget = settings.computedDailyTargetMl;
    final effectiveTarget = settings.effectiveDailyTargetMl;

    return Container(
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
              '(${weight.toStringAsFixed(1)}kg × 35ml) + ${metabolicCalories}ml + ${activityBonus}ml = ${computedTarget}ml/day',
              style: AppTypography.mono(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'base: ${baseFromWeight}ml (35ml/kg) · metabolic: ${metabolicCalories}ml (15ml/100kcal) · activity: +${activityBonus}ml',
            style: AppTypography.mono(fontSize: 10.5, color: colors.textTertiary),
          ),
        ],
      ),
    );
  }
}

/// Bordered metric row adapting between horizontal Row and stacked Column on large text scale.
class OnboardingMetricRow extends StatelessWidget {
  final String label;
  final String helper;
  final Widget child;

  const OnboardingMetricRow({
    super.key,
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
