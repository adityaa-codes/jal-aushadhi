import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/water_vessel_gauge.dart';
import '../../view_models/dashboard_view_model.dart';

/// Compact v2 hydration row featuring the glass vessel gauge and 1-tap primary container pill.
class DashboardWaterCard extends StatelessWidget {
  final DashboardViewModel viewModel;
  final VoidCallback? onOpenWater;

  const DashboardWaterCard({
    super.key,
    required this.viewModel,
    this.onOpenWater,
  });

  Future<void> _logPrimaryContainer(BuildContext context) async {
    final ml = viewModel.settings.primaryWaterContainerMl;
    final label = viewModel.settings.primaryWaterContainerLabel;
    final targetTime = DateTime.now();
    final log = await viewModel.quickAddWater(
      ml,
      mealContext: label,
      timestamp: targetTime,
    );
    if (log == null || !context.mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '+$ml ml logged',
      icon: Icons.water_drop_rounded,
      actionLabel: 'undo',
      accentColor: colors.slateBlue,
      onAction: () async {
        await viewModel.deleteWaterLog(log.id);
        if (context.mounted) {
          AppFeedback.show(
            context,
            message: 'removed -$ml ml',
            icon: Icons.undo_rounded,
            haptic: FeedbackHaptic.selection,
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final percentage = (viewModel.waterProgress * 100).round();
    final primaryMl = viewModel.settings.primaryWaterContainerMl;
    final formatter = NumberFormat('#,###');

    return FocusableSurface(
      semanticLabel:
          'water progress ${viewModel.todayWaterMl} of ${viewModel.dailyTargetMl} ml. tap to open water.',
      shrinkWrap: false,
      borderRadius: BorderRadius.circular(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onOpenWater,
      child: Row(
        children: [
          WaterVesselGauge.mini(
            progress: viewModel.waterProgress,
            centerLabel: '$percentage%',
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TweenAnimationBuilder<int>(
                  tween: IntTween(
                    begin: viewModel.todayWaterMl,
                    end: viewModel.todayWaterMl,
                  ),
                  duration: AppMotion.durationOf(context, AppMotion.fill),
                  curve: AppMotion.curve,
                  builder: (context, ml, _) => Text(
                    '${formatter.format(ml)} / ${formatter.format(viewModel.dailyTargetMl)} ml',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    AnimatedSwitcher(
                      duration: AppMotion.durationOf(context, AppMotion.fast),
                      child: Icon(
                        viewModel.remainingWaterMl == 0
                            ? Icons.check_circle_outline_rounded
                            : Icons.schedule_rounded,
                        key: ValueKey<bool>(viewModel.remainingWaterMl == 0),
                        size: 13,
                        color: viewModel.remainingWaterMl == 0
                            ? colors.sage
                            : colors.textTertiary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        viewModel.waterPacingHint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.sans(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FocusableSurface(
            semanticLabel: 'add $primaryMl ml water',
            minHeight: 36,
            scaleFactor: 0.94,
            borderRadius: BorderRadius.circular(12),
            decoration: BoxDecoration(
              color: colors.slateBlueMuted,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            onTap: () => _logPrimaryContainer(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, size: 15, color: colors.slateBlue),
                const SizedBox(width: 3),
                Text(
                  '$primaryMl',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.slateBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
