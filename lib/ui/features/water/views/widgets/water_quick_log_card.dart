import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../view_models/water_view_model.dart';

/// Quick water volume buttons and custom stepper/timestamp logger scoped to quick add.
class WaterQuickLogCard extends StatelessWidget {
  final WaterViewModel viewModel;
  final int customStepperMl;
  final TimeOfDay? customTime;
  final VoidCallback onPickCustomTime;
  final VoidCallback onResetCustomTime;
  final VoidCallback onDecrementStepper;
  final VoidCallback onIncrementStepper;
  final void Function(int amount, String mealContext) onQuickLog;

  const WaterQuickLogCard({
    super.key,
    required this.viewModel,
    required this.customStepperMl,
    required this.customTime,
    required this.onPickCustomTime,
    required this.onResetCustomTime,
    required this.onDecrementStepper,
    required this.onIncrementStepper,
    required this.onQuickLog,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final nowTime = DateFormat('HH:mm').format(DateTime.now());
    final displayTime = customTime != null
        ? '${customTime!.hour.toString().padLeft(2, '0')}:${customTime!.minute.toString().padLeft(2, '0')}'
        : '$nowTime (now)';

    void logPreset(int amount) {
      final activeDue = viewModel.dynamicCadenceSlots
          .where((s) => !s.isBuffer && !s.isLogged && !s.isMissed)
          .firstOrNull;
      final contextLabel = activeDue?.label ?? 'quick';
      onQuickLog(amount, contextLabel);
    }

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
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'quick add',
                    style: AppTypography.labelMono.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tooltip(
                      message: 'Select log time',
                      excludeFromSemantics: true,
                      child: FocusableSurface(
                        semanticLabel: 'Select log time: $displayTime',
                        onTap: onPickCustomTime,
                        borderRadius: BorderRadius.circular(4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: customTime != null
                                ? colors.slateBlue
                                : colors.border,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.access_time,
                              size: 12,
                              color: customTime != null
                                  ? colors.slateBlue
                                  : colors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              displayTime,
                              style: AppTypography.mono(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: customTime != null
                                    ? colors.slateBlue
                                    : colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (customTime != null) ...[
                      const SizedBox(width: 2),
                      Tooltip(
                        message: 'Reset to default time',
                        excludeFromSemantics: true,
                        child: FocusableSurface(
                          semanticLabel: 'Reset to default time',
                          borderRadius: BorderRadius.circular(24),
                          alignment: Alignment.center,
                          onTap: () {
                            viewModel.playSelectionHaptic();
                            onResetCustomTime();
                          },
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              shape: BoxShape.circle,
                              border: Border.all(color: colors.border),
                            ),
                            child: Icon(
                              Icons.close,
                              size: 13,
                              color: colors.textTertiary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _PresetButton(label: '+150 ml', onTap: () => logPreset(150)),
              const SizedBox(width: 6),
              _PresetButton(label: '+250 ml', onTap: () => logPreset(250)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _PresetButton(label: '+500 ml', onTap: () => logPreset(500)),
              const SizedBox(width: 6),
              _PresetButton(label: '+750 ml', onTap: () => logPreset(750)),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'custom:',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    color: colors.textSecondary,
                  ),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StepperControl(
                      itemLabel: 'custom water',
                      valueText: '$customStepperMl ml',
                      onDecrement: customStepperMl > 50 ? onDecrementStepper : null,
                      onIncrement: customStepperMl < 2000 ? onIncrementStepper : null,
                      accentColor: colors.slateBlue,
                    ),
                    FocusableSurface(
                      semanticLabel: 'Log $customStepperMl ml water',
                      onTap: () => onQuickLog(customStepperMl, 'custom'),
                      borderRadius: BorderRadius.circular(4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.slateBlue,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'log',
                        style: AppTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Expanded(
      child: FocusableSurface(
        semanticLabel: 'Quick log $label water',
        onTap: onTap,
        shrinkWrap: false,
        borderRadius: BorderRadius.circular(3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          label,
          style: AppTypography.mono(fontSize: 11.5, color: colors.textPrimary),
        ),
      ),
    );
  }
}
