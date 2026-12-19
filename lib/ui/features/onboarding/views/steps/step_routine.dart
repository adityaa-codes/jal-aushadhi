import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/onboarding_view_model.dart';
import 'onboarding_routine_cards.dart';

/// Step 2: Sleep/wake anchors, meal schedule, circadian validation, and pause buffers.
class OnboardingStepRoutine extends StatelessWidget {
  final OnboardingViewModel viewModel;

  const OnboardingStepRoutine({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final s = viewModel.settings;
    final issues = viewModel.circadianValidationIssues;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stackCards = textScale > 1.45 || constraints.maxWidth < 340;
        final wakeCard = OnboardingRoutineTimeCard(
          title: 'wake-up',
          time: s.wakeTime,
          icon: Icons.wb_sunny_outlined,
          accentColor: colors.alertAmber,
          onTap: () => showThemedTimePicker(
            context,
            currentHhMm: s.wakeTime,
            onSelected: (time) => viewModel.updateRoutineTimes(wake: time),
          ),
        );
        final sleepCard = OnboardingRoutineTimeCard(
          title: 'sleep time',
          time: s.sleepTime,
          icon: Icons.bedtime_outlined,
          accentColor: colors.slateBlue,
          onTap: () => showThemedTimePicker(
            context,
            currentHhMm: s.sleepTime,
            onSelected: (time) => viewModel.updateRoutineTimes(sleep: time),
          ),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            Semantics(
              header: true,
              child: Text(
                'daily routine & meal rhythm',
                style: AppTypography.headlineMedium.copyWith(
                  color: colors.textPrimary,
                ),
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
            if (stackCards) ...[
              wakeCard,
              const SizedBox(height: 8),
              sleepCard,
            ] else
              Row(
                children: [
                  Expanded(child: wakeCard),
                  const SizedBox(width: 10),
                  Expanded(child: sleepCard),
                ],
              ),
            const SizedBox(height: 16),
            Text(
              'meal schedule',
              style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
            ),
            const SizedBox(height: 8),
            if (stackCards) ...[
          OnboardingRoutineTimeCard(
            title: 'breakfast',
            time: s.breakfastTime,
            icon: Icons.free_breakfast_outlined,
            accentColor: colors.sage,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: s.breakfastTime,
              onSelected: (time) =>
                  viewModel.updateRoutineTimes(breakfast: time),
            ),
          ),
          const SizedBox(height: 8),
          OnboardingRoutineTimeCard(
            title: 'lunch',
            time: s.lunchTime,
            icon: Icons.restaurant_outlined,
            accentColor: colors.slateBlue,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: s.lunchTime,
              onSelected: (time) => viewModel.updateRoutineTimes(lunch: time),
            ),
          ),
          const SizedBox(height: 8),
          OnboardingRoutineTimeCard(
            title: 'dinner',
            time: s.dinnerTime,
            icon: Icons.dinner_dining_outlined,
            accentColor: colors.alertAmber,
            onTap: () => showThemedTimePicker(
              context,
              currentHhMm: s.dinnerTime,
              onSelected: (time) => viewModel.updateRoutineTimes(dinner: time),
            ),
          ),
        ] else
          Row(
            children: [
              Expanded(
                child: OnboardingRoutineTimeCard(
                  title: 'breakfast',
                  time: s.breakfastTime,
                  icon: Icons.free_breakfast_outlined,
                  accentColor: colors.sage,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: s.breakfastTime,
                    onSelected: (time) =>
                        viewModel.updateRoutineTimes(breakfast: time),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OnboardingRoutineTimeCard(
                  title: 'lunch',
                  time: s.lunchTime,
                  icon: Icons.restaurant_outlined,
                  accentColor: colors.slateBlue,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: s.lunchTime,
                    onSelected: (time) =>
                        viewModel.updateRoutineTimes(lunch: time),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OnboardingRoutineTimeCard(
                  title: 'dinner',
                  time: s.dinnerTime,
                  icon: Icons.dinner_dining_outlined,
                  accentColor: colors.alertAmber,
                  onTap: () => showThemedTimePicker(
                    context,
                    currentHhMm: s.dinnerTime,
                    onSelected: (time) =>
                        viewModel.updateRoutineTimes(dinner: time),
                  ),
                ),
              ),
            ],
          ),
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 12),
          OnboardingCircadianWarningBanner(issues: issues),
        ],
        const SizedBox(height: 16),
        _buildBuffersCard(colors, s.pauseBeforeMealMinutes, s.pauseAfterMealMinutes),
            const SizedBox(height: 14),
            const OnboardingRoutineRationaleCard(),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }

  Widget _buildBuffersCard(
    AppColorTokens colors,
    int preMinutes,
    int postMinutes,
  ) {
    return Container(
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
            style: AppTypography.mono(
              fontSize: 11.5,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: OnboardingViewModel.preMealPauseOptions.map((mins) {
              return CompactChip(
                label: '${mins}m',
                isSelected: preMinutes == mins,
                selectedColor: colors.sage,
                onTap: () => viewModel.updateMealPause(pre: mins),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text(
            'post-meal fluid pause:',
            style: AppTypography.mono(
              fontSize: 11.5,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: OnboardingViewModel.postMealPauseOptions.map((mins) {
              return CompactChip(
                label: '${mins}m',
                isSelected: postMinutes == mins,
                selectedColor: colors.sage,
                onTap: () => viewModel.updateMealPause(post: mins),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
