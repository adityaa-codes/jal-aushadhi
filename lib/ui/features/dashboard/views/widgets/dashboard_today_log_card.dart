import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/dashboard_view_model.dart';
import '../activity_log_screen.dart';

/// Displays today's unified water and dose timeline preview with navigation to the full log.
class DashboardTodayLogCard extends StatelessWidget {
  final DashboardViewModel viewModel;

  const DashboardTodayLogCard({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final allEvents = <_TimelineItem>[];

    for (final dl in viewModel.todayDoseLogs) {
      allEvents.add(
        _TimelineItem(
          id: dl.id,
          timestamp: dl.timestamp,
          title: '${dl.action}: ${dl.medicineName}',
          icon: dl.action == 'taken'
              ? Icons.check
              : (dl.action == 'snooze' ? Icons.snooze : Icons.skip_next),
          accentColor: dl.action == 'taken'
              ? colors.sage
              : (dl.action == 'snooze' ? colors.alertAmber : colors.textSecondary),
          isWater: false,
          medicineId: dl.medicineId,
          action: dl.action,
          notes: dl.notes,
        ),
      );
    }

    for (final wl in viewModel.todayWaterLogs) {
      allEvents.add(
        _TimelineItem(
          id: wl.id,
          timestamp: wl.timestamp,
          title: '+${wl.amountMl}ml water',
          icon: Icons.water_drop_outlined,
          accentColor: colors.slateBlue,
          isWater: true,
          amountMl: wl.amountMl,
        ),
      );
    }

    allEvents.sort((a, b) => b.timestamp.compareTo(a.timestamp));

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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'log',
                        style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${allEvents.length} items',
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
                    ),
                  ],
                ),
                TactilePressable(
                  scaleFactor: 0.92,
                  semanticLabel: 'Open full intake log',
                  onTap: () => _openFullLog(context),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      'full log →',
                      style: AppTypography.mono(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.slateBlue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (allEvents.isEmpty) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'no activity logged today',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            ...allEvents.take(6).map((e) {
              final timeStr = DateFormat('HH:mm').format(e.timestamp);
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: colors.border.withValues(alpha: 0.6)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: MergeSemantics(
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: e.accentColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.center,
                              child: Icon(e.icon, size: 13, color: e.accentColor),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              timeStr,
                              style: AppTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colors.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.title,
                                style: AppTypography.mono(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                                maxLines: textScale > 1.35 ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Tooltip(
                      message: 'Remove entry',
                      excludeFromSemantics: true,
                      child: TactilePressable(
                        scaleFactor: 0.85,
                        semanticLabel: 'Remove ${e.title}',
                        onTap: () => _handleRemoveEntry(context, e, colors),
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          child: Icon(Icons.close, size: 14, color: colors.textTertiary),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  void _openFullLog(BuildContext context) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ActivityLogScreen(dashboardVm: viewModel),
      ),
    );
  }

  Future<void> _handleRemoveEntry(
    BuildContext context,
    _TimelineItem entry,
    AppColorTokens colors,
  ) async {
    if (entry.isWater) {
      await viewModel.deleteWaterLog(entry.id);
      if (context.mounted) {
        AppFeedback.show(
          context,
          message: 'log removed (-${entry.amountMl}ml)',
          accentColor: colors.textTertiary,
        );
      }
    } else if (entry.medicineId != null) {
      final removed = await viewModel.deleteDoseLogById(entry.id);
      if (removed && context.mounted) {
        AppFeedback.show(
          context,
          message: '↺ ${entry.title.split(': ').last} cleared',
          accentColor: colors.textTertiary,
        );
      }
    }
  }
}

class _TimelineItem {
  final String id;
  final DateTime timestamp;
  final String title;
  final IconData icon;
  final Color accentColor;
  final bool isWater;
  final int? amountMl;
  final String? medicineId;
  final String? action;
  final String? notes;

  _TimelineItem({
    required this.id,
    required this.timestamp,
    required this.title,
    required this.icon,
    required this.accentColor,
    this.isWater = false,
    this.amountMl,
    this.medicineId,
    this.action,
    this.notes,
  });
}
