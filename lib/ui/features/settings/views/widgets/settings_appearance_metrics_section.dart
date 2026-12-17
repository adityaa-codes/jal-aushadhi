import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/theme_controller.dart';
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
    final isDark = ThemeController.instance.isDarkMode;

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
                    style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    isDark ? 'dark mode' : 'white mode',
                    key: ValueKey<bool>(isDark),
                    style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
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
                  if (!isDark) {
                    ThemeController.instance.setMode(ThemeMode.dark);
                    viewModel.updateSettings(viewModel.settings.copyWith(themeMode: 'dark'));
                  }
                },
              ),
              const SizedBox(width: 6),
              CompactChip(
                label: 'white',
                isSelected: !isDark,
                selectedColor: colors.sage,
                onTap: () {
                  if (isDark) {
                    ThemeController.instance.setMode(ThemeMode.light);
                    viewModel.updateSettings(viewModel.settings.copyWith(themeMode: 'light'));
                  }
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

    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'body metrics',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StepperControl(
                itemLabel: 'body weight',
                valueText: '${s.bodyWeightKg.round()} kg',
                onDecrement: () {
                  if (s.bodyWeightKg > 30) {
                    viewModel.updateSettings(s.copyWith(bodyWeightKg: s.bodyWeightKg - 1));
                  }
                },
                onIncrement: () {
                  viewModel.updateSettings(s.copyWith(bodyWeightKg: s.bodyWeightKg + 1));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              StepperControl(
                itemLabel: 'daily calories',
                valueText: '${s.calorieTarget} kcal',
                onDecrement: () {
                  if (s.calorieTarget > 1000) {
                    viewModel.updateSettings(s.copyWith(calorieTarget: s.calorieTarget - 100));
                  }
                },
                onIncrement: () {
                  viewModel.updateSettings(s.copyWith(calorieTarget: s.calorieTarget + 100));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'activity:',
                style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary),
              ),
              const SizedBox(height: 8),
              Row(
                children: ['sedentary', 'moderate', 'intense'].map((lvl) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2.5),
                      child: CompactChip(
                        label: lvl,
                        isSelected: s.activityLevel == lvl,
                        selectedColor: colors.slateBlue,
                        onTap: () => viewModel.updateSettings(s.copyWith(activityLevel: lvl)),
                      ),
                    ),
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
              border: Border.all(color: colors.slateBlue.withValues(alpha: 0.4)),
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
                      Text('target:', style: AppTypography.labelMono.copyWith(color: colors.textTertiary)),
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
                  '(${s.bodyWeightKg.round()}kg × 35ml) + (${s.calorieTarget}kcal × 0.15ml)',
                  style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
