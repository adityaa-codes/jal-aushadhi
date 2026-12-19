import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../../domain/models/water_log.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Displays today's water entries with one-tap deletion.
class WaterTodayLogsCard extends StatelessWidget {
  final List<WaterLog> logs;
  final ValueChanged<WaterLog> onDeleteLog;

  const WaterTodayLogsCard({
    super.key,
    required this.logs,
    required this.onDeleteLog,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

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
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    "today's log",
                    style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${logs.length} logged',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (logs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Text(
                  'no water logged yet today.',
                  style: AppTypography.mono(fontSize: 13, color: colors.textTertiary),
                ),
              ),
            )
          else
            ...logs.map((log) {
              final timeStr = DateFormat('HH:mm').format(log.timestamp);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: colors.slateBlue.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      alignment: Alignment.center,
                      child: Icon(Icons.water_drop_outlined, size: 14, color: colors.slateBlue),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: MergeSemantics(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              timeStr,
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.slateBlue,
                              ),
                            ),
                            Text(
                              '+${log.amountMl}ml',
                              style: AppTypography.mono(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              log.mealContext,
                              style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete ${log.amountMl}ml water log',
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      padding: EdgeInsets.zero,
                      onPressed: () => onDeleteLog(log),
                      icon: Icon(Icons.close, size: 16, color: colors.textTertiary),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
