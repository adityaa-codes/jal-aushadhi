import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../../../core/widgets/stepper_control.dart';

/// Inventory count, refill alert threshold (`<= totalQuantity`), pack capacity, and critical alarm toggle.
class MedicineFormInventorySection extends StatelessWidget {
  final bool isEditing;
  final String stockUnit;
  final int currentStock;
  final int refillThreshold;
  final int totalQuantity;
  final bool isCritical;
  final VoidCallback onDecrementStock;
  final VoidCallback onIncrementStock;
  final VoidCallback onDecrementThreshold;
  final VoidCallback onIncrementThreshold;
  final VoidCallback onDecrementTotal;
  final VoidCallback onIncrementTotal;
  final ValueChanged<bool> onCriticalChanged;

  const MedicineFormInventorySection({
    super.key,
    required this.isEditing,
    required this.stockUnit,
    required this.currentStock,
    required this.refillThreshold,
    required this.totalQuantity,
    required this.isCritical,
    required this.onDecrementStock,
    required this.onIncrementStock,
    required this.onDecrementThreshold,
    required this.onIncrementThreshold,
    required this.onDecrementTotal,
    required this.onIncrementTotal,
    required this.onCriticalChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final maxThreshold = totalQuantity > 0 ? totalQuantity : 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'refill alert & inventory',
          style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final stockCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'current stock',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                StepperControl(
                  itemLabel: 'current stock',
                  valueText: '$currentStock $stockUnit',
                  onDecrement: currentStock > 0 ? onDecrementStock : null,
                  onIncrement: onIncrementStock,
                  accentColor: colors.textPrimary,
                ),
              ],
            );
            final thresholdCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'alert when below',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                StepperControl(
                  itemLabel: 'refill threshold',
                  valueText: '$refillThreshold $stockUnit',
                  onDecrement:
                      refillThreshold > 1 ? onDecrementThreshold : null,
                  onIncrement:
                      refillThreshold < maxThreshold ? onIncrementThreshold : null,
                  accentColor: colors.alertAmber,
                ),
              ],
            );
            if (constraints.maxWidth < 400 || textScale > 1.25) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  stockCol,
                  const SizedBox(height: 10),
                  thresholdCol,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: stockCol),
                const SizedBox(width: 12),
                Expanded(child: thresholdCol),
              ],
            );
          },
        ),
        if (isEditing) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  'total pack capacity',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
                StepperControl(
                  itemLabel: 'total pack capacity',
                  valueText: '$totalQuantity $stockUnit',
                  onDecrement:
                      totalQuantity > currentStock && totalQuantity > 1
                          ? onDecrementTotal
                          : null,
                  onIncrement: onIncrementTotal,
                  accentColor: colors.sage,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isCritical
                  ? colors.alertRed.withValues(alpha: 0.6)
                  : colors.border,
            ),
          ),
          child: MergeSemantics(
            child: Row(
              children: [
                Icon(
                  Icons.priority_high,
                  size: 16,
                  color: isCritical ? colors.alertRed : colors.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'life-critical medication',
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isCritical ? colors.alertRed : colors.textPrimary,
                        ),
                      ),
                      Text(
                        'triggers loud continuous alarm stream',
                        style: AppTypography.mono(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                CompactSwitch(
                  semanticLabel: 'life-critical medication',
                  value: isCritical,
                  activeThumbColor: colors.alertRed,
                  activeTrackColor: colors.alertRedMuted,
                  onChanged: onCriticalChanged,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
