import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';
import '../../../../core/widgets/icon_tile_badge.dart';
import '../../../../core/widgets/stepper_control.dart';
import '../../../../../domain/models/medicine.dart';

/// Computes clean 5-unit aligned refill steps (`1 -> 5 -> 10` and `10 -> 5 -> 1`).
int stepRefillAmount(int current, {required bool increment}) {
  const minVal = 1;
  const maxVal = 500;
  if (increment) {
    if (current < 5) return 5;
    final nextMultiple = ((current ~/ 5) + 1) * 5;
    return nextMultiple.clamp(minVal, maxVal);
  }
  if (current <= 5) return minVal;
  final prevMultiple = ((current - 1) ~/ 5) * 5;
  return prevMultiple.clamp(minVal, maxVal);
}

/// Shows the medication stock refill dialog returning the confirmed refill count or `null`.
Future<int?> showMedicineRefillDialog(
  BuildContext context, {
  required Medicine medicine,
}) {
  var refillAmount = 30;
  return showDialog<int>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          return AlertDialog(
            backgroundColor: colors.surface,
            elevation: 0,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: [
                IconTileBadge(
                  icon: Icons.inventory_2_outlined,
                  color: colors.sage,
                  size: 38,
                  iconSize: 19,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'refill ${medicine.name}',
                      style: AppTypography.headlineSmall.copyWith(
                        fontSize: 17,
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'current stock: ${medicine.currentStock} / ${medicine.totalQuantity}',
                    style: AppTypography.mono(
                      fontSize: 12.5,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: StepperControl(
                      itemLabel: 'refill amount',
                      valueText: '+$refillAmount',
                      accentColor: colors.sage,
                      onDecrement: refillAmount > 1
                          ? () => setDialogState(
                                () => refillAmount = stepRefillAmount(
                                  refillAmount,
                                  increment: false,
                                ),
                              )
                          : null,
                      onIncrement: refillAmount < 500
                          ? () => setDialogState(
                                () => refillAmount = stepRefillAmount(
                                  refillAmount,
                                  increment: true,
                                ),
                              )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [10, 15, 30, 60].map((preset) {
                        return CompactChip(
                          label: '+$preset',
                          semanticLabel: 'Refill $preset units',
                          isSelected: refillAmount == preset,
                          selectedColor: colors.sage,
                          onTap: () =>
                              setDialogState(() => refillAmount = preset),
                        );
                      }).toList(),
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
                  style: AppTypography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.sage,
                  foregroundColor: colors.onPrimary,
                ),
                onPressed: () => Navigator.pop(ctx, refillAmount),
                child: Text(
                  'confirm refill',
                  style: AppTypography.sans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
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

/// Shows a destructive confirmation dialog before removing [medicine] from the locker.
Future<bool?> showDeleteMedicineDialog(
  BuildContext context, {
  required Medicine medicine,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            IconTileBadge(
              icon: Icons.delete_outline_rounded,
              color: colors.alertRed,
              backgroundColor: colors.alertRedMuted,
              size: 38,
              iconSize: 19,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'delete medicine',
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
          child: Text(
            'remove ${medicine.name} from locker? this cannot be undone.',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 13.5,
              height: 1.45,
              color: colors.textSecondary,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'cancel',
              style: AppTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.alertRed,
              foregroundColor: colors.onPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'delete',
              style: AppTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
