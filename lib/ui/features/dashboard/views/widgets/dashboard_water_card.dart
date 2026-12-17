import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../data/services/vibration_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/monochrome_fill_bar.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../../../core/widgets/themed_time_picker.dart';
import '../../view_models/dashboard_view_model.dart';

/// Daily hydration goal progress card and quick-log action row on the Dashboard.
class DashboardWaterCard extends StatelessWidget {
  final DashboardViewModel viewModel;

  const DashboardWaterCard({super.key, required this.viewModel});

  Future<void> _quickAddWater(BuildContext context, int amount) async {
    final now = DateTime.now();
    final log = await viewModel.quickAddWater(amount, timestamp: now);
    final timeStr = DateFormat('HH:mm').format(now);
    if (!context.mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '✓ +${amount}ml logged at $timeStr',
      actionLabel: 'undo',
      accentColor: colors.slateBlue,
      onAction: () async {
        await viewModel.deleteWaterLog(log.id);
        if (context.mounted) {
          AppFeedback.show(context, message: 'log removed (-${amount}ml)');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final percentage = (viewModel.waterProgress * 100).round();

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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'water',
                  style: AppTypography.labelMono.copyWith(color: colors.slateBlue),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.slateBlueMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '$percentage%',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.slateBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(
                  '${NumberFormat('#,###').format(viewModel.todayWaterMl)} / ${NumberFormat('#,###').format(viewModel.dailyTargetMl)} ml',
                  style: AppTypography.mono(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '${viewModel.remainingWaterMl} ml left',
                  style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: viewModel.waterProgress,
            fillColor: colors.slateBlue,
            height: 8,
            semanticLabel: 'Daily hydration progress',
          ),
          const SizedBox(height: 12),
          if (MediaQuery.textScalerOf(context).scale(1.0) > 1.35) ...[
            Row(
              children: [
                _QuickWaterButton(
                  label: '+150ml',
                  onTap: () => _quickAddWater(context, 150),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+250ml',
                  onTap: () => _quickAddWater(context, 250),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _QuickWaterButton(
                  label: '+500ml',
                  onTap: () => _quickAddWater(context, 500),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+custom',
                  onTap: () => _showCustomWaterDialog(context),
                ),
              ],
            ),
          ] else
            Row(
              children: [
                _QuickWaterButton(
                  label: '+150ml',
                  onTap: () => _quickAddWater(context, 150),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+250ml',
                  onTap: () => _quickAddWater(context, 250),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+500ml',
                  onTap: () => _quickAddWater(context, 500),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+custom',
                  onTap: () => _showCustomWaterDialog(context),
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _showCustomWaterDialog(BuildContext rootContext) {
    int customAmount = 300;
    TimeOfDay selectedTime = TimeOfDay.now();

    showDialog<void>(
      context: rootContext,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final colors = AppColors.of(ctx);
            final now = DateTime.now();
            final timeStr =
                '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}';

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
                      border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
                    ),
                    child: Icon(Icons.water_drop_outlined, size: 20, color: colors.slateBlueLight),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'custom water',
                      style: AppTypography.headlineSmall.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () {
                              if (customAmount > 50) {
                                VibrationService.instance.selection();
                                setDialogState(() => customAmount -= 50);
                              }
                            },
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
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: () {
                              VibrationService.instance.selection();
                              setDialogState(() => customAmount += 50);
                            },
                            icon: const Icon(Icons.add, size: 20),
                            color: colors.textPrimary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 6,
                      runSpacing: 6,
                      children: [150, 250, 350, 500].map((preset) {
                        final isSelected = customAmount == preset;
                        return Semantics(
                          button: true,
                          selected: isSelected,
                          label: 'Select $preset ml preset',
                          excludeSemantics: true,
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                VibrationService.instance.selection();
                                setDialogState(() => customAmount = preset);
                              },
                              borderRadius: BorderRadius.circular(8),
                              focusColor: colors.borderFocused.withValues(alpha: 0.25),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                                child: Center(
                                  widthFactor: 1,
                                  child: Ink(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? colors.slateBlueMuted.withValues(alpha: 0.35)
                                          : colors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected ? colors.slateBlue : colors.border,
                                      ),
                                    ),
                                    child: Text(
                                      '${preset}ml',
                                      style: AppTypography.mono(
                                        fontSize: 12,
                                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                        color: isSelected ? colors.slateBlueLight : colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Semantics(
                      button: true,
                      label: 'Change custom log time: $timeStr',
                      excludeSemantics: true,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () async {
                            final picked = await showThemedTimeOfDayPicker(
                              ctx,
                              initialTime: selectedTime,
                            );
                            if (picked != null && ctx.mounted) {
                              setDialogState(() => selectedTime = picked);
                            }
                          },
                          borderRadius: BorderRadius.circular(8),
                          focusColor: colors.borderFocused.withValues(alpha: 0.25),
                          child: Ink(
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: colors.border),
                            ),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 48),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Icon(Icons.access_time, size: 16, color: colors.slateBlueLight),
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
                          ),
                        ),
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
                    style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.slateBlue,
                    foregroundColor: colors.onPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                    final log = await viewModel.quickAddWater(
                      customAmount,
                      mealContext: 'custom',
                      timestamp: logDate,
                    );
                    if (rootContext.mounted) {
                      final rootColors = AppColors.of(rootContext);
                      AppFeedback.show(
                        rootContext,
                        message: '✓ +${customAmount}ml logged at $timeStr',
                        actionLabel: 'undo',
                        accentColor: rootColors.slateBlue,
                        onAction: () async {
                          await viewModel.deleteWaterLog(log.id);
                          if (rootContext.mounted) {
                            AppFeedback.show(rootContext, message: 'log removed (-${customAmount}ml)');
                          }
                        },
                      );
                    }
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
}

class _QuickWaterButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickWaterButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        scaleFactor: 0.94,
        semanticLabel: 'Log $label water',
        child: AnimatedContainer(
          duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: textScale > 1.35 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
