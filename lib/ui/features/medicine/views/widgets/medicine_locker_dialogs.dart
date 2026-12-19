import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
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
                    color: colors.sageMuted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.sage.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: 20,
                    color: colors.sage,
                  ),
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
                  'current stock: ${medicine.currentStock}/${medicine.totalQuantity}',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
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
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    spacing: 6,
                    runSpacing: 6,
                    children: [10, 15, 30, 60].map((preset) {
                      final selected = refillAmount == preset;
                      return FocusableSurface(
                        semanticLabel: 'Refill $preset units',
                        semanticSelected: selected,
                        borderRadius: BorderRadius.circular(6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.sageMuted.withValues(alpha: 0.4)
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: selected ? colors.sage : colors.border,
                          ),
                        ),
                        onTap: () =>
                            setDialogState(() => refillAmount = preset),
                        child: Text(
                          '+$preset',
                          style: AppTypography.mono(
                            fontSize: 12,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? colors.sageLight
                                : colors.textSecondary,
                          ),
                        ),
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
                  style: AppTypography.mono(
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.sage,
                  foregroundColor: colors.onPrimary,
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx, refillAmount),
                child: Text(
                  'confirm refill',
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
                color: colors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.alertRed.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(
                Icons.delete_outline,
                size: 20,
                color: colors.alertRed,
              ),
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
              color: colors.textPrimary,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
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
              backgroundColor: colors.alertRed,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'delete',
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
}
