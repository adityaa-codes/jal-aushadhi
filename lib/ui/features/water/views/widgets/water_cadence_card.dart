import 'package:material_ui/material_ui.dart';
import '../../../../../domain/models/water_log.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/water_view_model.dart';
import 'water_cadence_slot_row.dart';

/// Displays the adaptive hydration schedule, digestion pause windows, and slot action triggers.
class WaterCadenceCard extends StatelessWidget {
  final WaterViewModel viewModel;
  final ValueChanged<CadenceSlot> onLogSlot;
  final void Function(CadenceSlot slot)? onConfirmMissedSlot;
  final ValueChanged<WaterLog> onUnlogSlot;

  const WaterCadenceCard({
    super.key,
    required this.viewModel,
    required this.onLogSlot,
    this.onConfirmMissedSlot,
    required this.onUnlogSlot,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final slots = viewModel.dynamicCadenceSlots;
    final s = viewModel.settings;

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
              runSpacing: 4,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'schedule',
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
          const SizedBox(height: 2),
          Text(
            'buffer: ${s.pauseBeforeMealMinutes}m pre-meal · ${s.pauseAfterMealMinutes}m post-meal',
            style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
          ),
          const SizedBox(height: 10),
          if (viewModel.isBehindPace) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: colors.slateBlueMuted.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: colors.slateBlue.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Text('⚡ ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'adaptive pacing active',
                          style: AppTypography.labelMono.copyWith(
                            color: colors.slateBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${viewModel.remainingTargetMl}ml remaining · recalibrated across ${viewModel.activeSlotsCount} slots to guarantee 100% daily target fulfillment',
                          style: AppTypography.mono(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          ...slots.map((slot) {
            if (slot.isBuffer) {
              return WaterDigestionBufferRow(
                note: slot.bufferLabel ?? 'meal digestion pause',
              );
            }
            return WaterCadenceSlotRow(
              slot: slot,
              onLog: slot.recommendedMl > 0
                  ? () {
                      if (slot.isMissed && onConfirmMissedSlot != null) {
                        onConfirmMissedSlot!(slot);
                      } else {
                        onLogSlot(slot);
                      }
                    }
                  : null,
              onUnlog: slot.matchedLog != null
                  ? () => onUnlogSlot(slot.matchedLog!)
                  : null,
            );
          }),
        ],
      ),
    );
  }
}
