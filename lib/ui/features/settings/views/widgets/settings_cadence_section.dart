import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_cadence_controls.dart';
import 'settings_section_card.dart';

/// Daily wake/sleep/meal timing, digestive pause buffers, and custom water target section.
class SettingsCadenceSection extends StatelessWidget {
  final SettingsViewModel viewModel;

  const SettingsCadenceSection({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;
    final stackMeals = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;

    return SettingsSectionCard(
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
                Semantics(
                  header: true,
                  child: Text(
                    'schedule & hydration',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${s.wakeTime} - ${s.sleepTime}',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (stackMeals) ...[
            SettingsTimeChip(
              label: 'wake',
              time: s.wakeTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.wakeTime,
                onSelected: (val) =>
                    viewModel.updateSettings(s.copyWith(wakeTime: val)),
              ),
            ),
            const SizedBox(height: 8),
            SettingsTimeChip(
              label: 'sleep',
              time: s.sleepTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.sleepTime,
                onSelected: (val) =>
                    viewModel.updateSettings(s.copyWith(sleepTime: val)),
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: SettingsTimeChip(
                    label: 'wake',
                    time: s.wakeTime,
                    onTap: () => showThemedTimePicker(
                      context,
                      currentHhMm: s.wakeTime,
                      onSelected: (val) =>
                          viewModel.updateSettings(s.copyWith(wakeTime: val)),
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
                      onSelected: (val) =>
                          viewModel.updateSettings(s.copyWith(sleepTime: val)),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 8),
          if (stackMeals) ...[
            SettingsTimeChip(
              label: 'breakfast',
              time: s.breakfastTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.breakfastTime,
                onSelected: (val) =>
                    viewModel.updateSettings(s.copyWith(breakfastTime: val)),
              ),
            ),
            const SizedBox(height: 8),
            SettingsTimeChip(
              label: 'lunch',
              time: s.lunchTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.lunchTime,
                onSelected: (val) =>
                    viewModel.updateSettings(s.copyWith(lunchTime: val)),
              ),
            ),
            const SizedBox(height: 8),
            SettingsTimeChip(
              label: 'dinner',
              time: s.dinnerTime,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: s.dinnerTime,
                onSelected: (val) =>
                    viewModel.updateSettings(s.copyWith(dinnerTime: val)),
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
                      onSelected: (val) => viewModel.updateSettings(
                        s.copyWith(breakfastTime: val),
                      ),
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
                      onSelected: (val) =>
                          viewModel.updateSettings(s.copyWith(lunchTime: val)),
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
                      onSelected: (val) =>
                          viewModel.updateSettings(s.copyWith(dinnerTime: val)),
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),
          SettingsMealPausePicker(
            title: 'pre-meal pause',
            subtitle:
                'pauses water reminders before breakfast, lunch, and dinner',
            selectedMinutes: s.pauseBeforeMealMinutes,
            onSelected: (mins) => viewModel.updateSettings(
              s.copyWith(pauseBeforeMealMinutes: mins),
            ),
          ),
          const SizedBox(height: 14),
          SettingsMealPausePicker(
            title: 'post-meal pause',
            subtitle:
                'digestion rest window after meals before next hydration reminder',
            selectedMinutes: s.pauseAfterMealMinutes,
            onSelected: (mins) => viewModel.updateSettings(
              s.copyWith(pauseAfterMealMinutes: mins),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 10),
          SettingsTargetOverrideRow(viewModel: viewModel),
        ],
      ),
    );
  }
}
