import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/onboarding_view_model.dart';

/// Step 2: Sleep/wake anchors, meal schedule, and digestive pause buffers.
class OnboardingStepRoutine extends StatelessWidget {
  final OnboardingViewModel viewModel;

  const OnboardingStepRoutine({super.key, required this.viewModel});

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
            'daily routine & meal rhythm',
            style: AppTypography.headlineMedium.copyWith(color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'sets circadian baseline anchors and digestive pauses to prevent enzyme dilution during digestion.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        Text(
          'circadian sleep-wake cycle',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _TimePickerCard(
                title: 'wake-up',
                time: viewModel.settings.wakeTime,
                icon: Icons.wb_sunny_outlined,
                accentColor: colors.alertAmber,
                onTap: () => showThemedTimePicker(
                  context,
                  currentHhMm: viewModel.settings.wakeTime,
                  onSelected: (time) => viewModel.updateRoutineTimes(wake: time),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _TimePickerCard(
                title: 'sleep time',
                time: viewModel.settings.sleepTime,
                icon: Icons.bedtime_outlined,
                accentColor: colors.slateBlue,
                onTap: () => showThemedTimePicker(
                  context,
                  currentHhMm: viewModel.settings.sleepTime,
                  onSelected: (time) => viewModel.updateRoutineTimes(sleep: time),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'meal schedule',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 8),
        if (MediaQuery.textScalerOf(context).scale(1.0) > 1.45) ...[
          _TimePickerCard(
            title: 'breakfast',
            time: viewModel.settings.breakfastTime,
            icon: Icons.free_breakfast_outlined,
            accentColor: colors.sage,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: viewModel.settings.breakfastTime,
              onSelected: (time) => viewModel.updateRoutineTimes(breakfast: time),
            ),
          ),
          const SizedBox(height: 8),
          _TimePickerCard(
            title: 'lunch',
            time: viewModel.settings.lunchTime,
            icon: Icons.restaurant_outlined,
            accentColor: colors.slateBlue,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: viewModel.settings.lunchTime,
              onSelected: (time) => viewModel.updateRoutineTimes(lunch: time),
            ),
          ),
          const SizedBox(height: 8),
          _TimePickerCard(
            title: 'dinner',
            time: viewModel.settings.dinnerTime,
            icon: Icons.dinner_dining_outlined,
            accentColor: colors.alertAmber,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: viewModel.settings.dinnerTime,
              onSelected: (time) => viewModel.updateRoutineTimes(dinner: time),
            ),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: _TimePickerCard(
                  title: 'breakfast',
                  time: viewModel.settings.breakfastTime,
                  icon: Icons.free_breakfast_outlined,
                  accentColor: colors.sage,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: viewModel.settings.breakfastTime,
                    onSelected: (time) => viewModel.updateRoutineTimes(breakfast: time),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TimePickerCard(
                  title: 'lunch',
                  time: viewModel.settings.lunchTime,
                  icon: Icons.restaurant_outlined,
                  accentColor: colors.slateBlue,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: viewModel.settings.lunchTime,
                    onSelected: (time) => viewModel.updateRoutineTimes(lunch: time),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TimePickerCard(
                  title: 'dinner',
                  time: viewModel.settings.dinnerTime,
                  icon: Icons.dinner_dining_outlined,
                  accentColor: colors.alertAmber,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: viewModel.settings.dinnerTime,
                    onSelected: (time) => viewModel.updateRoutineTimes(dinner: time),
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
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
                'digestion pause buffers',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              const SizedBox(height: 4),
              Text(
                'silences fluid alerts to prevent gastric juice dilution',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'pre-meal fluid pause:',
                style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [0, 15, 30, 45].map((mins) {
                  return CompactChip(
                    label: '${mins}m',
                    isSelected: viewModel.settings.pauseBeforeMealMinutes == mins,
                    selectedColor: colors.sage,
                    onTap: () => viewModel.updateMealPause(pre: mins),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text(
                'post-meal fluid pause:',
                style: AppTypography.mono(fontSize: 11.5, color: colors.textSecondary),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [0, 15, 30, 45, 60].map((mins) {
                  return CompactChip(
                    label: '${mins}m',
                    isSelected: viewModel.settings.pauseAfterMealMinutes == mins,
                    selectedColor: colors.sage,
                    onTap: () => viewModel.updateMealPause(post: mins),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.biotech_outlined, size: 20, color: colors.sage),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'clinical rationale · gastric enzyme dilution',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: colors.sage,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'drinking significant fluid volumes immediately before or after meals dilutes hydrochloric acid (HCl) and pepsin enzymes in gastric juice, impairing digestive kinetics. Jal-Aushadhi silences water reminders during these digestion buffer windows.',
                      style: AppTypography.sans(
                        fontSize: 12,
                        color: colors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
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

class _TimePickerCard extends StatelessWidget {
  final String title;
  final String time;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _TimePickerCard({
    required this.title,
    required this.time,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return TactilePressable(
      semanticLabel: '$title time: $time. Tap to edit',
      onTap: onTap,
      scaleFactor: 0.96,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: accentColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title.toLowerCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(fontSize: 11, color: colors.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              time,
              style: AppTypography.mono(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
