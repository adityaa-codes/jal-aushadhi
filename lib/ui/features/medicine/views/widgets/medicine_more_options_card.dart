import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/medicine.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/focusable_surface.dart';
import 'medicine_form_schedule_section.dart';

/// Unified expandable `more options` card grouping optional dose, days, stock, and reminders.
class MedicineMoreOptionsCard extends StatelessWidget {
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final TextEditingController dosageController;
  final FocusNode dosageFocusNode;
  final String? dosageError;
  final ValueChanged<String> onDosageChanged;
  final List<String> allowedUnits;
  final String selectedUnit;
  final ValueChanged<String> onUnitChanged;
  final bool isCustomDaysMode;
  final String frequency;
  final bool isAsNeeded;
  final Set<int> customWeekdays;
  final ValueChanged<String> onSelectDayPreset;
  final VoidCallback onSelectCustomDays;
  final ValueChanged<int> onToggleWeekday;
  final ValueChanged<bool> onAsNeededChanged;
  final String stockUnit;
  final int currentStock;
  final VoidCallback onDecrementStock;
  final VoidCallback onIncrementStock;
  final int refillThreshold;
  final VoidCallback onDecrementRefill;
  final VoidCallback onIncrementRefill;
  final bool isCritical;
  final ValueChanged<bool> onCriticalChanged;
  final TextEditingController instructionsController;

  const MedicineMoreOptionsCard({
    super.key,
    required this.expanded,
    required this.onToggleExpanded,
    required this.dosageController,
    required this.dosageFocusNode,
    required this.dosageError,
    required this.onDosageChanged,
    required this.allowedUnits,
    required this.selectedUnit,
    required this.onUnitChanged,
    required this.isCustomDaysMode,
    required this.frequency,
    required this.isAsNeeded,
    required this.customWeekdays,
    required this.onSelectDayPreset,
    required this.onSelectCustomDays,
    required this.onToggleWeekday,
    required this.onAsNeededChanged,
    required this.stockUnit,
    required this.currentStock,
    required this.onDecrementStock,
    required this.onIncrementStock,
    required this.refillThreshold,
    required this.onDecrementRefill,
    required this.onIncrementRefill,
    required this.isCritical,
    required this.onCriticalChanged,
    required this.instructionsController,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FocusableSurface(
            semanticLabel: expanded ? 'hide more options' : 'show more options',
            shrinkWrap: false,
            haptic: SurfaceHaptic.selection,
            borderRadius: BorderRadius.circular(14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: onToggleExpanded,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'more options',
                        style: AppTypography.sans(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'dose, days, stock, reminders',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          fontSize: 11.5,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0.0,
                  duration: AppMotion.durationOf(context, AppMotion.medium),
                  curve: AppMotion.curve,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ClipRect(
            child: AnimatedSize(
              duration: AppMotion.durationOf(context, AppMotion.medium),
              curve: AppMotion.curve,
              alignment: Alignment.topCenter,
              child: AnimatedOpacity(
                opacity: expanded ? 1.0 : 0.0,
                duration: AppMotion.durationOf(context, AppMotion.medium),
                curve: AppMotion.curve,
                child: !expanded
                    ? const SizedBox(width: double.infinity, height: 0)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Divider(
                              height: 1,
                              color: colors.textPrimary.withValues(alpha: 0.07),
                            ),
                            const SizedBox(height: 12),
                            const _OptionSectionHeader(
                              title: 'dose',
                              trailing: 'optional',
                            ),
                            const SizedBox(height: 8),
                            _buildDoseControls(context, colors),
                            const SizedBox(height: 14),
                            Divider(
                              height: 1,
                              color: colors.textPrimary.withValues(alpha: 0.07),
                            ),
                            const SizedBox(height: 12),
                            const _OptionSectionHeader(
                              title: 'days',
                              trailing: 'which days to remind',
                            ),
                            const SizedBox(height: 8),
                            _buildDaysControls(context, colors),
                            const SizedBox(height: 14),
                            Divider(
                              height: 1,
                              color: colors.textPrimary.withValues(alpha: 0.07),
                            ),
                            const SizedBox(height: 12),
                            const _OptionSectionHeader(title: 'stock & refills'),
                            const SizedBox(height: 8),
                            _InlineStepperRow(
                              label: 'in stock ($stockUnit)',
                              value: currentStock,
                              onDecrement: onDecrementStock,
                              onIncrement: onIncrementStock,
                            ),
                            const SizedBox(height: 8),
                            _InlineStepperRow(
                              label: 'refill warning at',
                              value: refillThreshold,
                              onDecrement: onDecrementRefill,
                              onIncrement: onIncrementRefill,
                            ),
                            const SizedBox(height: 14),
                            Divider(
                              height: 1,
                              color: colors.textPrimary.withValues(alpha: 0.07),
                            ),
                            const SizedBox(height: 12),
                            const _OptionSectionHeader(title: 'reminders & note'),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'urgent reminder',
                                        style: AppTypography.bodySmall.copyWith(
                                          color: colors.textPrimary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Text(
                                        'louder alert for important doses',
                                        style: AppTypography.sans(
                                          fontSize: 11,
                                          color: colors.textTertiary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                CompactSwitch(
                                  semanticLabel: 'urgent reminder toggle',
                                  value: isCritical,
                                  activeTrackColor: colors.alertRed,
                                  onChanged: onCriticalChanged,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: instructionsController,
                              style: AppTypography.bodySmall
                                  .copyWith(color: colors.textPrimary),
                              decoration: const InputDecoration(
                                hintText: 'short note (optional)',
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoseControls(BuildContext context, AppColorTokens colors) {
    final isLargeText = AppMotion.isLargeText(context);
    final input = TextField(
      controller: dosageController,
      focusNode: dosageFocusNode,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: onDosageChanged,
      style: AppTypography.mono(
        fontSize: 13.5,
        color: colors.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      decoration: InputDecoration(
        hintText: 'e.g. 500',
        errorText: dosageError,
      ),
    );
    final units = Wrap(
      spacing: 4,
      runSpacing: 0,
      children: allowedUnits
          .map(
            (u) => CompactChip(
              label: u,
              isSelected: selectedUnit == u,
              selectedColor: colors.slateBlue,
              onTap: () => onUnitChanged(u),
            ),
          )
          .toList(),
    );

    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [input, const SizedBox(height: 8), units],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 100, child: input),
        const SizedBox(width: 10),
        Expanded(child: units),
      ],
    );
  }

  Widget _buildDaysControls(BuildContext context, AppColorTokens colors) {
    final isLargeText = AppMotion.isLargeText(context);
    const dayChoices = [
      (label: 'every day', value: Medicine.freqDaily, isCustom: false),
      (label: 'weekdays', value: Medicine.freqWeekdays, isCustom: false),
      (label: 'weekends', value: Medicine.freqWeekends, isCustom: false),
      (label: 'pick days', value: 'custom', isCustom: true),
    ];

    Widget buildDayPill(
      ({String label, String value, bool isCustom}) choice, {
      bool fill = false,
    }) {
      final selected = choice.isCustom
          ? isCustomDaysMode
          : (!isCustomDaysMode && frequency == choice.value);
      void onTap() {
        if (choice.isCustom) {
          onSelectCustomDays();
        } else {
          onSelectDayPreset(choice.value);
        }
      }

      if (!fill) {
        return CompactChip(
          label: choice.label,
          isSelected: selected,
          selectedColor: colors.sage,
          onTap: onTap,
        );
      }
      final bg = selected
          ? Color.alphaBlend(colors.sage.withValues(alpha: 0.14), colors.surface)
          : colors.surfaceElevated;
      return Expanded(
        child: FocusableSurface(
          semanticLabel: choice.label,
          semanticSelected: selected,
          shrinkWrap: false,
          minHeight: 32,
          haptic: SurfaceHaptic.selection,
          borderRadius: BorderRadius.circular(10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? colors.sage.withValues(alpha: 0.55)
                  : colors.textPrimary.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          alignment: Alignment.center,
          onTap: onTap,
          child: Text(
            choice.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: AppTypography.sans(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? colors.sage : colors.textSecondary,
              height: 1.0,
            ),
          ),
        ),
      );
    }

    final selector = isLargeText
        ? Wrap(
            spacing: 4,
            runSpacing: 0,
            children: dayChoices.map((c) => buildDayPill(c)).toList(),
          )
        : Row(
            children: [
              for (int i = 0; i < dayChoices.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                buildDayPill(dayChoices[i], fill: true),
              ],
            ],
          );

    final weekdayChoices = MedicineFormScheduleSection.weekdayChoices;
    Widget buildWeekdayPill(
      ({int weekday, String label}) choice, {
      bool fill = false,
    }) {
      final selected = customWeekdays.contains(choice.weekday);
      void onTap() => onToggleWeekday(choice.weekday);
      if (!fill) {
        return CompactChip(
          label: choice.label,
          isSelected: selected,
          selectedColor: colors.slateBlue,
          onTap: onTap,
        );
      }
      final bg = selected
          ? Color.alphaBlend(
              colors.slateBlue.withValues(alpha: 0.16),
              colors.surface,
            )
          : colors.surfaceElevated;
      return Expanded(
        child: FocusableSurface(
          semanticLabel: choice.label,
          semanticSelected: selected,
          shrinkWrap: false,
          minHeight: 32,
          haptic: SurfaceHaptic.selection,
          borderRadius: BorderRadius.circular(9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? colors.slateBlue.withValues(alpha: 0.55)
                  : colors.textPrimary.withValues(alpha: 0.08),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          alignment: Alignment.center,
          onTap: onTap,
          child: Text(
            choice.label,
            maxLines: 1,
            overflow: TextOverflow.clip,
            textAlign: TextAlign.center,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
            style: AppTypography.mono(
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? colors.slateBlue : colors.textSecondary,
              height: 1.0,
            ),
          ),
        ),
      );
    }

    final weekdayStrip = isLargeText
        ? Wrap(
            spacing: 4,
            runSpacing: 0,
            children: weekdayChoices.map((c) => buildWeekdayPill(c)).toList(),
          )
        : Row(
            children: [
              for (int i = 0; i < weekdayChoices.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                buildWeekdayPill(weekdayChoices[i], fill: true),
              ],
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedOpacity(
          opacity: isAsNeeded ? 0.45 : 1.0,
          duration: AppMotion.durationOf(context, AppMotion.fast),
          child: selector,
        ),
        ClipRect(
          child: AnimatedSize(
            duration: AppMotion.durationOf(context, AppMotion.medium),
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: AnimatedOpacity(
              opacity: isCustomDaysMode ? 1.0 : 0.0,
              duration: AppMotion.durationOf(context, AppMotion.fast),
              child: !isCustomDaysMode
                  ? const SizedBox(width: double.infinity, height: 0)
                  : Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: weekdayStrip,
                    ),
            ),
          ),
        ),
        if (!isCustomDaysMode && frequency == Medicine.freqTwice) ...[
          const SizedBox(height: 6),
          Text(
            'legacy twice-daily entry · pick a day option above to switch to meal times',
            style: AppTypography.sans(fontSize: 11, color: colors.alertAmber),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'only when needed',
                    style: AppTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    'no scheduled reminder · log anytime',
                    style: AppTypography.sans(
                      fontSize: 11,
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            CompactSwitch(
              semanticLabel: 'only when needed toggle',
              value: isAsNeeded,
              activeTrackColor: colors.slateBlue,
              onChanged: onAsNeededChanged,
            ),
          ],
        ),
      ],
    );
  }
}

class _OptionSectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;

  const _OptionSectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.sans(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: AppTypography.mono(
              fontSize: 10.5,
              color: colors.textTertiary,
            ),
          ),
      ],
    );
  }
}

class _InlineStepperRow extends StatelessWidget {
  final String label;
  final int value;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _InlineStepperRow({
    required this.label,
    required this.value,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(color: colors.textPrimary),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(999),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FocusableSurface(
                semanticLabel: 'decrease $label',
                minHeight: 28,
                scaleFactor: 0.92,
                haptic: SurfaceHaptic.selection,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                onTap: onDecrement,
                child: Icon(
                  Icons.remove_rounded,
                  size: 16,
                  color: colors.textSecondary,
                ),
              ),
              SizedBox(
                width: 34,
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              FocusableSurface(
                semanticLabel: 'increase $label',
                minHeight: 28,
                scaleFactor: 0.92,
                haptic: SurfaceHaptic.selection,
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                onTap: onIncrement,
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: colors.sage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
