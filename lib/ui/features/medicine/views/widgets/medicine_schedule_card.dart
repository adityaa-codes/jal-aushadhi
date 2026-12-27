import 'package:material_ui/material_ui.dart';
import '../../../../../domain/utils/meal_anchor.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/focusable_surface.dart';

/// Grouped `when` selector for breakfast, lunch, dinner (`before` / `after`), and custom times.
class MedicineScheduleCard extends StatelessWidget {
  final bool isEditing;
  final bool isAsNeeded;
  final int selectedScheduleCount;
  final MealAnchor? selectedAnchor;
  final Set<MealAnchor> selectedAnchors;
  final List<String> customTimes;
  final ValueChanged<MealAnchor> onToggleMealAnchor;
  final VoidCallback onAddCustomTime;
  final ValueChanged<String> onRemoveCustomTime;

  const MedicineScheduleCard({
    super.key,
    required this.isEditing,
    required this.isAsNeeded,
    required this.selectedScheduleCount,
    required this.selectedAnchor,
    required this.selectedAnchors,
    required this.customTimes,
    required this.onToggleMealAnchor,
    required this.onAddCustomTime,
    required this.onRemoveCustomTime,
  });

  bool _isSelected(MealAnchor anchor) =>
      isEditing ? selectedAnchor == anchor : selectedAnchors.contains(anchor);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'when',
              style: AppTypography.sans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
            if (isAsNeeded) ...[
              const SizedBox(width: 8),
              Text(
                'as needed · no reminder',
                style: AppTypography.mono(
                  fontSize: 10.5,
                  color: colors.textTertiary,
                ),
              ),
            ] else if (!isEditing && selectedScheduleCount > 1) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.alertAmberMuted,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$selectedScheduleCount selected',
                  style: AppTypography.mono(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.alertAmber,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        AnimatedOpacity(
          opacity: isAsNeeded ? 0.4 : 1.0,
          duration: AppMotion.durationOf(context, AppMotion.fast),
          child: IgnorePointer(
            ignoring: isAsNeeded,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceElevated.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _MealAnchorGroupRow(
                    icon: Icons.free_breakfast_rounded,
                    label: 'breakfast',
                    beforeAnchor: MealAnchor.beforeBreakfast,
                    afterAnchor: MealAnchor.afterBreakfast,
                    isSelected: _isSelected,
                    onToggle: onToggleMealAnchor,
                  ),
                  Divider(
                    height: 4,
                    color: colors.textPrimary.withValues(alpha: 0.06),
                  ),
                  _MealAnchorGroupRow(
                    icon: Icons.wb_sunny_rounded,
                    label: 'lunch',
                    beforeAnchor: MealAnchor.beforeLunch,
                    afterAnchor: MealAnchor.afterLunch,
                    isSelected: _isSelected,
                    onToggle: onToggleMealAnchor,
                  ),
                  Divider(
                    height: 4,
                    color: colors.textPrimary.withValues(alpha: 0.06),
                  ),
                  _MealAnchorGroupRow(
                    icon: Icons.restaurant_rounded,
                    label: 'dinner',
                    beforeAnchor: MealAnchor.beforeDinner,
                    afterAnchor: MealAnchor.afterDinner,
                    isSelected: _isSelected,
                    onToggle: onToggleMealAnchor,
                  ),
                  Divider(
                    height: 4,
                    color: colors.textPrimary.withValues(alpha: 0.06),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: _CustomTimesGroupRow(
                      customTimes: customTimes,
                      isEditing: isEditing,
                      onAddTime: onAddCustomTime,
                      onRemoveTime: onRemoveCustomTime,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MealAnchorGroupRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final MealAnchor beforeAnchor;
  final MealAnchor afterAnchor;
  final bool Function(MealAnchor) isSelected;
  final ValueChanged<MealAnchor> onToggle;

  const _MealAnchorGroupRow({
    required this.icon,
    required this.label,
    required this.beforeAnchor,
    required this.afterAnchor,
    required this.isSelected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLargeText = AppMotion.isLargeText(context);
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: colors.alertAmber),
        const SizedBox(width: 7),
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
    final chips = Wrap(
      spacing: 4,
      runSpacing: 0,
      children: [
        CompactChip(
          label: beforeAnchor.shortLabel,
          semanticLabel: beforeAnchor.label,
          isSelected: isSelected(beforeAnchor),
          selectedColor: colors.alertAmber,
          onTap: () => onToggle(beforeAnchor),
        ),
        CompactChip(
          label: afterAnchor.shortLabel,
          semanticLabel: afterAnchor.label,
          isSelected: isSelected(afterAnchor),
          selectedColor: colors.alertAmber,
          onTap: () => onToggle(afterAnchor),
        ),
      ],
    );

    if (isLargeText) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [title, chips],
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: title),
        chips,
      ],
    );
  }
}

class _CustomTimesGroupRow extends StatelessWidget {
  final List<String> customTimes;
  final bool isEditing;
  final VoidCallback onAddTime;
  final ValueChanged<String> onRemoveTime;

  const _CustomTimesGroupRow({
    required this.customTimes,
    required this.isEditing,
    required this.onAddTime,
    required this.onRemoveTime,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.schedule_rounded, size: 15, color: colors.slateBlue),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'custom',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ),
            FocusableSurface(
              semanticLabel: 'add custom time',
              minHeight: 28,
              scaleFactor: 0.95,
              haptic: SurfaceHaptic.selection,
              borderRadius: BorderRadius.circular(999),
              decoration: BoxDecoration(
                color: colors.slateBlueMuted,
                borderRadius: BorderRadius.circular(999),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              onTap: onAddTime,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 13, color: colors.slateBlue),
                  const SizedBox(width: 3),
                  Text(
                    isEditing && customTimes.isNotEmpty ? 'change' : 'time',
                    style: AppTypography.sans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.slateBlue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (customTimes.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 4,
            runSpacing: 0,
            children: customTimes
                .map(
                  (time) => FocusableSurface(
                    semanticLabel: isEditing
                        ? 'custom time $time'
                        : 'remove custom time $time',
                    minHeight: 28,
                    scaleFactor: 0.94,
                    haptic: SurfaceHaptic.selection,
                    borderRadius: BorderRadius.circular(999),
                    decoration: BoxDecoration(
                      color: colors.slateBlueMuted,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: colors.slateBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    onTap: isEditing ? onAddTime : () => onRemoveTime(time),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          time,
                          style: AppTypography.mono(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: colors.slateBlue,
                          ),
                        ),
                        if (!isEditing) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: colors.slateBlue,
                          ),
                        ],
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}
