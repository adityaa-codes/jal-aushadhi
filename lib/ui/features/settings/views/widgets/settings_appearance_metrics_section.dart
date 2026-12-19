import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/domain_bounds.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Appearance theme switcher section (dark mode / white mode).
class SettingsThemeSection extends StatelessWidget {
  final SettingsViewModel viewModel;

  const SettingsThemeSection({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return SettingsSectionCard(
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'appearance',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: disableAnimations
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: Text(
                    isDark ? 'dark mode' : 'white mode',
                    key: ValueKey<bool>(isDark),
                    style: AppTypography.mono(
                      fontSize: 12,
                      color: colors.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CompactChip(
                  label: 'dark',
                  isSelected: isDark,
                  selectedColor: colors.slateBlue,
                  onTap: () {
                    if (!isDark) viewModel.setThemeMode('dark');
                  },
                ),
                const SizedBox(width: 6),
                CompactChip(
                  label: 'white',
                  isSelected: !isDark,
                  selectedColor: colors.sage,
                  onTap: () {
                    if (isDark) viewModel.setThemeMode('light');
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Body weight, daily calorie expenditure, and activity level formula section.
class SettingsFormulaSection extends StatelessWidget {
  final SettingsViewModel viewModel;

  const SettingsFormulaSection({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;
    final activityBonus = switch (s.activityLevel) {
      'moderate' => 200,
      'intense' => 450,
      _ => 0,
    };

    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'body metrics',
              style: AppTypography.headlineSmall.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'weight',
                      style: AppTypography.mono(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      '35 ml/kg baseline',
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                StepperControl(
                  itemLabel: 'body weight',
                  valueText: '${s.bodyWeightKg.round()} kg',
                  onDecrement: s.bodyWeightKg > DomainBounds.minBodyWeightKg
                      ? () => viewModel.updateSettings(
                            s.copyWith(
                              bodyWeightKg: (s.bodyWeightKg - 1).clamp(
                                DomainBounds.minBodyWeightKg,
                                DomainBounds.maxBodyWeightKg,
                              ),
                            ),
                          )
                      : null,
                  onIncrement: s.bodyWeightKg < DomainBounds.maxBodyWeightKg
                      ? () => viewModel.updateSettings(
                            s.copyWith(
                              bodyWeightKg: (s.bodyWeightKg + 1).clamp(
                                DomainBounds.minBodyWeightKg,
                                DomainBounds.maxBodyWeightKg,
                              ),
                            ),
                          )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'calories',
                      style: AppTypography.mono(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      '+0.15 ml/kcal metabolic',
                      style: AppTypography.mono(
                        fontSize: 12,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                StepperControl(
                  itemLabel: 'daily calories',
                  valueText: '${s.calorieTarget} kcal',
                  onDecrement: s.calorieTarget > DomainBounds.minCalorieTarget
                      ? () => viewModel.updateSettings(
                            s.copyWith(
                              calorieTarget: (s.calorieTarget - 100).clamp(
                                DomainBounds.minCalorieTarget,
                                DomainBounds.maxCalorieTarget,
                              ),
                            ),
                          )
                      : null,
                  onIncrement: s.calorieTarget < DomainBounds.maxCalorieTarget
                      ? () => viewModel.updateSettings(
                            s.copyWith(
                              calorieTarget: (s.calorieTarget + 100).clamp(
                                DomainBounds.minCalorieTarget,
                                DomainBounds.maxCalorieTarget,
                              ),
                            ),
                          )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'activity:',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: ['sedentary', 'moderate', 'intense'].map((lvl) {
                  return CompactChip(
                    label: lvl,
                    isSelected: s.activityLevel == lvl,
                    selectedColor: colors.slateBlue,
                    onTap: () =>
                        viewModel.updateSettings(s.copyWith(activityLevel: lvl)),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: colors.slateBlueMuted.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: colors.slateBlue.withValues(alpha: 0.4),
              ),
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
                    runSpacing: 4,
                    children: [
                      Text(
                        'target:',
                        style: AppTypography.labelMono.copyWith(
                          color: colors.textTertiary,
                        ),
                      ),
                      Text(
                        '${s.computedDailyTargetMl} ml/day',
                        style: AppTypography.mono(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.slateBlueLight,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '(${s.bodyWeightKg.round()}kg × 35ml) + (${s.calorieTarget}kcal × 0.15ml) + ${activityBonus}ml activity',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
