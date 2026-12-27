import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'compact_chip.dart';
import 'focusable_surface.dart';
import 'icon_tile_badge.dart';
import 'themed_time_picker.dart';
import 'vibration_scope.dart';

/// Displays the calm v2 custom water bottom sheet (`50..2000 ml`) with time selection.
Future<void> showCustomWaterDialog(
  BuildContext rootContext, {
  int initialAmountMl = 300,
  required Future<void> Function(int amountMl, DateTime timestamp, String timeStr)
      onConfirm,
}) {
  const minAmount = 50;
  const maxAmount = 2000;
  const presets = [150, 250, 350, 500];
  var customAmount = initialAmountMl.clamp(minAmount, maxAmount);
  var selectedTime = TimeOfDay.now();

  return showModalBottomSheet<void>(
    context: rootContext,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.of(rootContext).surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final colors = AppColors.of(ctx);
          final now = DateTime.now();
          final timeStr =
              '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';

          void hapticSelection() {
            VibrationScope.maybeOf(ctx)?.selection();
          }

          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                20 + MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textTertiary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      IconTileBadge(
                        icon: Icons.water_drop_rounded,
                        color: colors.slateBlue,
                        size: 36,
                        iconSize: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            'custom water',
                            style: AppTypography.headlineSmall.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        FocusableSurface(
                          semanticLabel: 'Decrease custom water',
                          scaleFactor: 0.92,
                          haptic: SurfaceHaptic.selection,
                          borderRadius: BorderRadius.circular(999),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          padding: const EdgeInsets.all(10),
                          onTap: customAmount > minAmount
                              ? () => setSheetState(
                                    () => customAmount = (customAmount - 50)
                                        .clamp(minAmount, maxAmount),
                                  )
                              : null,
                          child: Icon(
                            Icons.remove_rounded,
                            size: 20,
                            color: customAmount > minAmount
                                ? colors.textPrimary
                                : colors.textTertiary.withValues(alpha: 0.4),
                          ),
                        ),
                        Expanded(
                          child: Semantics(
                            label: 'Custom water amount: $customAmount ml',
                            excludeSemantics: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '$customAmount',
                                    style: AppTypography.mono(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: colors.slateBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'ml',
                                    style: AppTypography.mono(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        FocusableSurface(
                          semanticLabel: 'Increase custom water',
                          scaleFactor: 0.92,
                          haptic: SurfaceHaptic.selection,
                          borderRadius: BorderRadius.circular(999),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          padding: const EdgeInsets.all(10),
                          onTap: customAmount < maxAmount
                              ? () => setSheetState(
                                    () => customAmount = (customAmount + 50)
                                        .clamp(minAmount, maxAmount),
                                  )
                              : null,
                          child: Icon(
                            Icons.add_rounded,
                            size: 20,
                            color: customAmount < maxAmount
                                ? colors.slateBlue
                                : colors.textTertiary.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: presets.map((preset) {
                        return CompactChip(
                          label: '$preset ml',
                          semanticLabel: 'Select $preset ml preset',
                          isSelected: customAmount == preset,
                          selectedColor: colors.slateBlue,
                          onTap: () {
                            hapticSelection();
                            setSheetState(() => customAmount = preset);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FocusableSurface(
                    shrinkWrap: false,
                    semanticLabel: 'Change custom log time: $timeStr',
                    haptic: SurfaceHaptic.selection,
                    borderRadius: BorderRadius.circular(14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onTap: () async {
                      final picked = await showThemedTimeOfDayPicker(
                        ctx,
                        initialTime: selectedTime,
                      );
                      if (picked != null && ctx.mounted) {
                        setSheetState(() => selectedTime = picked);
                      }
                    },
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 18,
                          color: colors.slateBlue,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'logged at $timeStr',
                            style: AppTypography.mono(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'cancel',
                            style: AppTypography.sans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colors.slateBlue,
                            foregroundColor: colors.onPrimary,
                          ),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            final logDate = DateTime(
                              now.year,
                              now.month,
                              now.day,
                              selectedTime.hour,
                              selectedTime.minute,
                            );
                            await onConfirm(customAmount, logDate, timeStr);
                          },
                          child: Text(
                            'log water',
                            style: AppTypography.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: colors.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
