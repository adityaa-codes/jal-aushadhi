import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/custom_water_dialog.dart';
import '../../../../core/widgets/monochrome_fill_bar.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/dashboard_view_model.dart';

/// Daily hydration goal progress card and quick-log action row on the Dashboard.
class DashboardWaterCard extends StatelessWidget {
  final DashboardViewModel viewModel;

  const DashboardWaterCard({super.key, required this.viewModel});

  Future<void> _logWaterAndAnnounce(
    BuildContext context,
    int amount, {
    String mealContext = 'interval',
    DateTime? timestamp,
    String? timeLabel,
  }) async {
    final targetTime = timestamp ?? DateTime.now();
    final log = await viewModel.quickAddWater(
      amount,
      mealContext: mealContext,
      timestamp: targetTime,
    );
    final timeStr = timeLabel ?? DateFormat('HH:mm').format(targetTime);
    if (log == null || !context.mounted) return;
    final colors = AppColors.of(context);
    AppFeedback.show(
      context,
      message: '✓ +${amount}ml logged at $timeStr',
      actionLabel: 'undo',
      accentColor: colors.slateBlue,
      onAction: () async {
        await viewModel.deleteWaterLog(log.id);
        if (context.mounted) {
          AppFeedback.show(context, message: 'log removed (-${amount}ml)');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final percentage = (viewModel.waterProgress * 100).round();
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;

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
              Semantics(
                header: true,
                child: Text(
                  'water',
                  style: AppTypography.labelMono.copyWith(color: colors.slateBlue),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.slateBlueMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: colors.slateBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '$percentage%',
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.slateBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 2,
              children: [
                Text(
                  '${NumberFormat('#,###').format(viewModel.todayWaterMl)} / ${NumberFormat('#,###').format(viewModel.dailyTargetMl)} ml',
                  style: AppTypography.mono(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '${viewModel.remainingWaterMl} ml left',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: viewModel.waterProgress,
            fillColor: colors.slateBlue,
            height: 8,
            semanticLabel: 'Daily hydration progress',
          ),
          const SizedBox(height: 12),
          if (isLargeText) ...[
            Row(
              children: [
                _QuickWaterButton(
                  label: '+150ml',
                  onTap: () => _logWaterAndAnnounce(context, 150),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+250ml',
                  onTap: () => _logWaterAndAnnounce(context, 250),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _QuickWaterButton(
                  label: '+500ml',
                  onTap: () => _logWaterAndAnnounce(context, 500),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+custom',
                  onTap: () => _openCustomDialog(context),
                ),
              ],
            ),
          ] else
            Row(
              children: [
                _QuickWaterButton(
                  label: '+150ml',
                  onTap: () => _logWaterAndAnnounce(context, 150),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+250ml',
                  onTap: () => _logWaterAndAnnounce(context, 250),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+500ml',
                  onTap: () => _logWaterAndAnnounce(context, 500),
                ),
                const SizedBox(width: 6),
                _QuickWaterButton(
                  label: '+custom',
                  onTap: () => _openCustomDialog(context),
                ),
              ],
            ),
        ],
      ),
    );
  }

  void _openCustomDialog(BuildContext context) {
    showCustomWaterDialog(
      context,
      onConfirm: (amount, logDate, timeStr) => _logWaterAndAnnounce(
        context,
        amount,
        mealContext: 'custom',
        timestamp: logDate,
        timeLabel: timeStr,
      ),
    );
  }
}

class _QuickWaterButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickWaterButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    return Expanded(
      child: TactilePressable(
        onTap: onTap,
        scaleFactor: 0.94,
        semanticLabel: 'Log $label water',
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.border),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: textScale > 1.35 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
