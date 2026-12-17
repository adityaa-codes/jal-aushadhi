import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/activity_log_view_model.dart';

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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border.withValues(alpha: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: accentColor.withValues(alpha: 0.4)),
            ),
            alignment: Alignment.center,
            child: Icon(iconData, size: 15, color: accentColor),
          ),
          const SizedBox(width: 10),
          Expanded(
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
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textTertiary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        item.isWater ? 'water' : (item.action ?? 'dose'),
                        style: AppTypography.mono(
                          fontSize: 10,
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
                      ? '+${item.amountMl ?? 0}ml water'
                      : (item.medicineName ?? 'medicine'),
                  style: AppTypography.mono(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.isWater && item.mealContext != null)
                  Text(
                    '${item.mealContext}',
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
                          '· ${item.notes!}',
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
                          '· ${item.instructions!}',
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
          const SizedBox(width: 8),
          Tooltip(
            message: 'Undo entry',
            excludeFromSemantics: true,
            child: TactilePressable(
              scaleFactor: 0.88,
              semanticLabel:
                  'Undo entry for ${item.isWater ? "${item.amountMl}ml water" : (item.medicineName ?? "medicine")}',
              onTap: onUndo,
              child: Container(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.undo, size: 12, color: colors.textTertiary),
                    const SizedBox(width: 4),
                    Text(
                      'undo',
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty state card shown when no timeline entries match the active range or filters.
class ActivityEmptyState extends StatelessWidget {
  final bool hasActiveFilters;
  final String selectedRange;
  final VoidCallback onResetFilters;

  const ActivityEmptyState({
    super.key,
    required this.hasActiveFilters,
    required this.selectedRange,
    required this.onResetFilters,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: colors.border),
            ),
            child: Icon(Icons.history_toggle_off, size: 22, color: colors.textTertiary),
          ),
          const SizedBox(height: 12),
          Text(
            'no intake entries found',
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'no logs match the active filter criteria'
                : 'no intake recorded for $selectedRange',
            style: AppTypography.sans(fontSize: 12.5, color: colors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (hasActiveFilters) ...[
            const SizedBox(height: 14),
            Tooltip(
              message: 'Reset all active filters',
              excludeFromSemantics: true,
              child: TactilePressable(
                semanticLabel: 'Reset all active filters',
                onTap: onResetFilters,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: colors.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'reset all filters',
                    style: AppTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
