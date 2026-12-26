import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/activity_log_view_model.dart';

export 'activity_empty_state.dart';

/// Timeline entry card rendering a single water or dose event with one-tap undo.
class ActivityTimelineTile extends StatelessWidget {
  final ActivityLogItem item;
  final bool showDatePrefix;
  final VoidCallback onUndo;

  const ActivityTimelineTile({
    super.key,
    required this.item,
    required this.showDatePrefix,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final timeStr = showDatePrefix
        ? DateFormat('MMM d · HH:mm').format(item.timestamp).toLowerCase()
        : DateFormat('HH:mm').format(item.timestamp);

    Color accentColor;
    IconData iconData;

    if (item.isWater) {
      accentColor = colors.slateBlue;
      iconData = Icons.water_drop_outlined;
    } else {
      switch (item.action?.toLowerCase()) {
        case 'taken':
          accentColor = colors.sage;
          iconData = Icons.check;
          break;
        case 'snooze':
        case 'snoozed':
          accentColor = colors.alertAmber;
          iconData = Icons.snooze;
          break;
        case 'skip':
        case 'skipped':
        default:
          accentColor = colors.alertRed;
          iconData = Icons.close;
          break;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(iconData, size: 16, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        timeStr,
                        style: AppTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: colors.textTertiary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.isWater ? 'water' : (item.action ?? 'dose'),
                          style: AppTypography.sans(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.isWater
                        ? '+${item.amountMl ?? 0} ml water'
                        : (item.medicineName ?? 'medicine').toLowerCase(),
                    style: item.isWater
                        ? AppTypography.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          )
                        : AppTypography.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
                    maxLines: MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (item.isWater && item.mealContext != null)
                    Text(
                      item.mealContext!.toLowerCase(),
                      style: AppTypography.sans(fontSize: 12, color: colors.textSecondary),
                    )
                  else if (!item.isWater)
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.dosage != null && item.unit != null)
                          Text(
                            '${item.dosage} ${item.unit}',
                            style: AppTypography.mono(
                              fontSize: 11.5,
                              color: colors.textSecondary,
                            ),
                          ),
                        if (item.notes != null && item.notes!.isNotEmpty)
                          Text(
                            '· ${item.notes!.toLowerCase()}',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        else if (item.instructions != null &&
                            item.instructions!.isNotEmpty)
                          Text(
                            '· ${item.instructions!.toLowerCase()}',
                            style: AppTypography.sans(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          TactilePressable(
            scaleFactor: 0.92,
            semanticLabel:
                'Undo entry for ${item.isWater ? "${item.amountMl}ml water" : (item.medicineName ?? "medicine")}',
            onTap: onUndo,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.undo_rounded, size: 13, color: colors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'undo',
                        style: AppTypography.sans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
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
}
