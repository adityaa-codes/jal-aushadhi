import 'package:flutter/material.dart';
import '../../../../../domain/models/user_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Daily wake/sleep/meal timing, digestive pause buffers, and custom water target section.
class SettingsCadenceSection extends StatelessWidget {
  final SettingsViewModel viewModel;

  const SettingsCadenceSection({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;

    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'schedule & hydration',
                    style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.wakeTime} - ${s.sleepTime}',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SettingsTimeChip(
                  label: 'wake',
                  time: s.wakeTime,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: s.wakeTime,
                    onSelected: (val) => viewModel.updateSettings(s.copyWith(wakeTime: val)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SettingsTimeChip(
                  label: 'sleep',
                  time: s.sleepTime,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: s.sleepTime,
                    onSelected: (val) => viewModel.updateSettings(s.copyWith(sleepTime: val)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (MediaQuery.textScalerOf(context).scale(1.0) > 1.35) ...[
            SettingsTimeChip(
              label: 'breakfast',
              time: s.breakfastTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.breakfastTime,
                onSelected: (val) => viewModel.updateSettings(s.copyWith(breakfastTime: val)),
              ),
            ),
            const SizedBox(height: 8),
            SettingsTimeChip(
              label: 'lunch',
              time: s.lunchTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.lunchTime,
                onSelected: (val) => viewModel.updateSettings(s.copyWith(lunchTime: val)),
              ),
            ),
            const SizedBox(height: 8),
            SettingsTimeChip(
              label: 'dinner',
              time: s.dinnerTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.dinnerTime,
                onSelected: (val) => viewModel.updateSettings(s.copyWith(dinnerTime: val)),
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: SettingsTimeChip(
                    label: 'breakfast',
                    time: s.breakfastTime,
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: s.breakfastTime,
                      onSelected: (val) => viewModel.updateSettings(s.copyWith(breakfastTime: val)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SettingsTimeChip(
                    label: 'lunch',
                    time: s.lunchTime,
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: s.lunchTime,
                      onSelected: (val) => viewModel.updateSettings(s.copyWith(lunchTime: val)),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SettingsTimeChip(
                    label: 'dinner',
                    time: s.dinnerTime,
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: s.dinnerTime,
                      onSelected: (val) => viewModel.updateSettings(s.copyWith(dinnerTime: val)),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),
          _MealPausePicker(
            title: 'pre-meal pause',
            subtitle: 'pauses water reminders before breakfast, lunch, and dinner',
            selectedMinutes: s.pauseBeforeMealMinutes,
            onSelected: (mins) =>
                viewModel.updateSettings(s.copyWith(pauseBeforeMealMinutes: mins)),
          ),
          const SizedBox(height: 14),
          _MealPausePicker(
            title: 'post-meal pause',
            subtitle: 'digestion rest window after meals before next hydration reminder',
            selectedMinutes: s.pauseAfterMealMinutes,
            onSelected: (mins) =>
                viewModel.updateSettings(s.copyWith(pauseAfterMealMinutes: mins)),
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),
          _TargetOverrideRow(viewModel: viewModel),
        ],
      ),
    );
  }
}

class _MealPausePicker extends StatelessWidget {
  final String title;
  final String subtitle;
  final int selectedMinutes;
  final ValueChanged<int> onSelected;

  const _MealPausePicker({
    required this.title,
    required this.subtitle,
    required this.selectedMinutes,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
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
                title,
                style: AppTypography.mono(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                '${selectedMinutes}m buffer',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [0, 15, 30, 45, 60].map((mins) {
            return CompactChip(
              label: '${mins}m',
              isSelected: selectedMinutes == mins,
              selectedColor: colors.slateBlue,
              onTap: () => onSelected(mins),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _TargetOverrideRow extends StatelessWidget {
  final SettingsViewModel viewModel;

  const _TargetOverrideRow({required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'target water intake',
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      if (s.customTargetWaterMl != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: colors.slateBlueMuted,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: colors.slateBlue.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            'custom',
                            style: AppTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: colors.slateBlue,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.customTargetWaterMl != null
                        ? 'formula: ${s.computedDailyTargetMl} ml (overridden)'
                        : 'formula-based: ${s.computedDailyTargetMl} ml',
                    style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
                  ),
                ],
              ),
              StepperControl(
                itemLabel: 'daily water target',
                valueText: '${s.effectiveDailyTargetMl} ml',
                onDecrement: () {
                  final current = s.effectiveDailyTargetMl;
                  if (current > UserSettings.minDailyTargetMl) {
                    viewModel.updateSettings(
                      s.copyWith(
                        customTargetWaterMl: (current - 100).clamp(
                          UserSettings.minDailyTargetMl,
                          UserSettings.maxDailyTargetMl,
                        ),
                      ),
                    );
                  }
                },
                onIncrement: () {
                  final current = s.effectiveDailyTargetMl;
                  if (current < UserSettings.maxDailyTargetMl) {
                    viewModel.updateSettings(
                      s.copyWith(
                        customTargetWaterMl: (current + 100).clamp(
                          UserSettings.minDailyTargetMl,
                          UserSettings.maxDailyTargetMl,
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        if (s.customTargetWaterMl != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TactilePressable(
              onTap: () {
                viewModel.updateSettings(s.copyWith(clearCustomTarget: true));
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh, size: 12, color: colors.textSecondary),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'reset to formula (${s.computedDailyTargetMl} ml)',
                        style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
