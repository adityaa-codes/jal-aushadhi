import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/water_view_model.dart';

/// Displays the responsive 7-day hydration intake bar chart.
class WaterWeeklyTrendCard extends StatelessWidget {
  final WaterViewModel viewModel;

  const WaterWeeklyTrendCard({super.key, required this.viewModel});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final points = viewModel.weeklyPoints;
    final maxMl = viewModel.settings.effectiveDailyTargetMl > 0
        ? (viewModel.settings.effectiveDailyTargetMl * 1.25)
        : 3000.0;
    final avgMl = viewModel.weeklyAverageMl.round();
    final chartSummary = points.isEmpty
        ? '7-day water intake chart, no intake history yet'
        : '7-day water intake chart, average $avgMl ml per day';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(4),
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
                    '7-day trend',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  'avg $avgMl ml/d',
                  style: AppTypography.mono(fontSize: 11, color: colors.slateBlue),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Semantics(
            container: true,
            label: chartSummary,
            child: points.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'no intake history yet',
                        style: AppTypography.mono(
                          fontSize: 11,
                          color: colors.textTertiary,
                        ),
                      ),
                    ),
                  )
                : SizedBox(
                height: 135,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: points.map((p) {
                    final double barFraction = p.totalMl <= 0
                        ? 0.0
                        : (p.totalMl / maxMl).clamp(0.08, 1.0).toDouble();
                    final isHighlight = p.isToday;

                    return Expanded(
                      child: Semantics(
                        label: '${p.dayLabel}: ${p.totalMl} ml',
                        excludeSemantics: true,
                        child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${(p.totalMl / 1000).toStringAsFixed(1)}k',
                              style: AppTypography.mono(
                                fontSize: 9,
                                color: isHighlight ? colors.slateBlue : colors.textTertiary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: barFraction,
                                child: Container(
                                  width: 20,
                                  decoration: BoxDecoration(
                                    color: p.totalMl <= 0
                                        ? Colors.transparent
                                        : (isHighlight
                                            ? colors.slateBlue
                                            : colors.surfaceElevated),
                                    borderRadius: BorderRadius.circular(2),
                                    border: p.totalMl <= 0
                                        ? null
                                        : Border.all(
                                            color: isHighlight
                                                ? colors.slateBlue
                                                : colors.border,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              p.dayLabel,
                              style: AppTypography.mono(
                                fontSize: 10,
                                fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w400,
                                color: isHighlight ? colors.textPrimary : colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
                ),
              ),
          ),
        ],
      ),
    );
  }
}
