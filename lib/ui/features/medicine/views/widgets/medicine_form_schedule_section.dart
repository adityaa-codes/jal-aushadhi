import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/themed_time_picker.dart';

/// Schedule time, frequency presets, custom weekday picker, meal relation, and notes.
class MedicineFormScheduleSection extends StatelessWidget {
  static const List<String> frequencyPresets = [
    'daily',
    'weekdays',
    'weekends',
    'twice',
    'as needed',
  ];

  static const List<({int weekday, String label})> weekdayChoices = [
    (weekday: DateTime.monday, label: 'mon'),
    (weekday: DateTime.tuesday, label: 'tue'),
    (weekday: DateTime.wednesday, label: 'wed'),
    (weekday: DateTime.thursday, label: 'thu'),
    (weekday: DateTime.friday, label: 'fri'),
    (weekday: DateTime.saturday, label: 'sat'),
    (weekday: DateTime.sunday, label: 'sun'),
  ];

  static const Map<String, int> _tokenMap = {
    'mon': DateTime.monday,
    'monday': DateTime.monday,
    'tue': DateTime.tuesday,
    'tues': DateTime.tuesday,
    'tuesday': DateTime.tuesday,
    'wed': DateTime.wednesday,
    'wednesday': DateTime.wednesday,
    'thu': DateTime.thursday,
    'thur': DateTime.thursday,
    'thurs': DateTime.thursday,
    'thursday': DateTime.thursday,
    'fri': DateTime.friday,
    'friday': DateTime.friday,
    'sat': DateTime.saturday,
    'saturday': DateTime.saturday,
    'sun': DateTime.sunday,
    'sunday': DateTime.sunday,
  };

  /// Parses an existing [frequency] into explicit weekday integers when custom days are set.
  static Set<int> parseCustomWeekdays(String frequency) {
    final normalized = frequency.trim().toLowerCase();
    if (frequencyPresets.contains(normalized)) return const <int>{};
    final result = <int>{};
    for (final match in RegExp(r'[a-z]+').allMatches(normalized)) {
      final day = _tokenMap[match.group(0)];
      if (day != null) result.add(day);
    }
    return result;
  }

  /// Formats [weekdays] into deterministic comma-separated labels such as `'mon, wed, fri'`.
  static String formatCustomWeekdays(Set<int> weekdays) {
    final ordered = weekdayChoices
        .where((c) => weekdays.contains(c.weekday))
        .map((c) => c.label)
        .toList();
    return ordered.isEmpty ? 'daily' : ordered.join(', ');
  }

  final String scheduledTime;
  final String frequency;
  final Set<int> customWeekdays;
  final bool isCustomDaysMode;
  final String foodTiming;
  final TextEditingController instructionsController;
  final FocusNode instructionsFocusNode;
  final ValueChanged<String> onScheduledTimeChanged;
  final ValueChanged<String> onFrequencyPresetSelected;
  final VoidCallback onCustomDaysSelected;
  final ValueChanged<int> onToggleCustomWeekday;
  final ValueChanged<String> onFoodTimingChanged;
  final VoidCallback onSubmitted;

  const MedicineFormScheduleSection({
    super.key,
    required this.scheduledTime,
    required this.frequency,
    required this.customWeekdays,
    required this.isCustomDaysMode,
    required this.foodTiming,
    required this.instructionsController,
    required this.instructionsFocusNode,
    required this.onScheduledTimeChanged,
    required this.onFrequencyPresetSelected,
    required this.onCustomDaysSelected,
    required this.onToggleCustomWeekday,
    required this.onFoodTimingChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'schedule & meal timing',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FocusableSurface(
              semanticLabel: 'Scheduled dose time $scheduledTime. Tap to change',
              borderRadius: BorderRadius.circular(6),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                border: Border.all(color: colors.border),
                borderRadius: BorderRadius.circular(6),
              ),
              alignment: Alignment.center,
              onTap: () => showThemedTimePicker(
                context,
                currentHhMm: scheduledTime,
                onSelected: onScheduledTimeChanged,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule,
                    size: 14,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    scheduledTime,
                    style: AppTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.sage,
                    ),
                  ),
                ],
              ),
            ),
            ...frequencyPresets.map((freq) {
              return CompactChip(
                label: freq,
                isSelected: !isCustomDaysMode && frequency.toLowerCase() == freq,
                selectedColor: colors.sage,
                onTap: () => onFrequencyPresetSelected(freq),
              );
            }),
            CompactChip(
              label: 'custom days',
              isSelected: isCustomDaysMode,
              selectedColor: colors.sage,
              onTap: onCustomDaysSelected,
            ),
          ],
        ),
        if (isCustomDaysMode) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: weekdayChoices.map((choice) {
              final selected = customWeekdays.contains(choice.weekday);
              return CompactChip(
                label: choice.label,
                isSelected: selected,
                selectedColor: colors.sage,
                onTap: () => onToggleCustomWeekday(choice.weekday),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: ['before food', 'with meal', 'after food', 'anytime'].map((
            food,
          ) {
            return CompactChip(
              label: food,
              isSelected: foodTiming == food,
              selectedColor: colors.sage,
              onTap: () => onFoodTimingChanged(food),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          'instructions / notes (optional)',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: instructionsController,
          focusNode: instructionsFocusNode,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onSubmitted(),
          style: AppTypography.mono(fontSize: 13, color: colors.textPrimary),
          decoration: const InputDecoration(
            labelText: 'instructions',
            hintText: 'e.g. take with water, avoid dairy',
          ),
        ),
      ],
    );
  }
}
