import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';
import 'themed_time_picker.dart';
import 'vibration_scope.dart';

/// Displays the reusable custom water amount (`50..2000 ml`) and timestamp dialog.
Future<void> showCustomWaterDialog(
  BuildContext rootContext, {
  int initialAmountMl = 300,
  required Future<void> Function(int amountMl, DateTime timestamp, String timeStr)
      onConfirm,
}) {
  const minAmount = 50;
  const maxAmount = 2000;
  var customAmount = initialAmountMl.clamp(minAmount, maxAmount);
  var selectedTime = TimeOfDay.now();

  return showDialog<void>(
    context: rootContext,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          final now = DateTime.now();
          final timeStr =
              '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';

          void hapticSelection() {
            VibrationScope.maybeOf(ctx)?.selection();
          }

          return AlertDialog(
            backgroundColor: colors.surface,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: colors.border, width: 1.2),
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.slateBlueMuted.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.slateBlue.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Icon(
                    Icons.water_drop_outlined,
                    size: 20,
                    color: colors.slateBlueLight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'custom water',
                      style: AppTypography.headlineSmall.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'Decrease custom water',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: customAmount > minAmount
                              ? () {
                                  hapticSelection();
                                  setDialogState(
                                    () => customAmount =
                                        (customAmount - 50).clamp(minAmount, maxAmount),
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.remove, size: 20),
                          color: colors.textPrimary,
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
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      color: colors.slateBlueLight,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'ml',
                                    style: AppTypography.mono(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase custom water',
                          constraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          onPressed: customAmount < maxAmount
                              ? () {
                                  hapticSelection();
                                  setDialogState(
                                    () => customAmount =
                                        (customAmount + 50).clamp(minAmount, maxAmount),
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.add, size: 20),
                          color: colors.textPrimary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 6,
                      runSpacing: 6,
                      children: [150, 250, 350, 500].map((preset) {
                        final isSelected = customAmount == preset;
                        return FocusableSurface(
                          semanticLabel: 'Select $preset ml preset',
                          semanticSelected: isSelected,
                          borderRadius: BorderRadius.circular(8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? colors.slateBlueMuted.withValues(alpha: 0.35)
                                : colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  isSelected ? colors.slateBlue : colors.border,
                            ),
                          ),
                          onTap: () {
                            hapticSelection();
                            setDialogState(() => customAmount = preset);
                          },
                          child: Text(
                            '${preset}ml',
                            style: AppTypography.mono(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? colors.slateBlueLight
                                  : colors.textSecondary,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FocusableSurface(
                    shrinkWrap: false,
                    semanticLabel: 'Change custom log time: $timeStr',
                    borderRadius: BorderRadius.circular(8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.border),
                    ),
                    onTap: () async {
                      final picked = await showThemedTimeOfDayPicker(
                        ctx,
                        initialTime: selectedTime,
                      );
                      if (picked != null && ctx.mounted) {
                        setDialogState(() => selectedTime = picked);
                      }
                    },
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 16,
                          color: colors.slateBlueLight,
                        ),
                        Text(
                          'logged at $timeStr',
                          style: AppTypography.mono(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          '(change)',
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: colors.slateBlueLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'cancel',
                  style: AppTypography.mono(
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.slateBlue,
                  foregroundColor: colors.onPrimary,
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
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
                  style: AppTypography.mono(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: colors.onPrimary,
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
