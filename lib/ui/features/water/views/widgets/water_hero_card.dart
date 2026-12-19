import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/monochrome_fill_bar.dart';
import '../../view_models/water_view_model.dart';

/// Displays daily water intake progress against computed or custom target volume.
class WaterHeroCard extends StatelessWidget {
  final WaterViewModel viewModel;
  final int percentage;

  const WaterHeroCard({
    super.key,
    required this.viewModel,
    required this.percentage,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final effectiveTarget = viewModel.settings.effectiveDailyTargetMl;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;

    final intakeText = Text(
      '${NumberFormat('#,###').format(viewModel.todayTotalMl)} / ${NumberFormat('#,###').format(effectiveTarget)} ml',
      style: AppTypography.mono(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: colors.slateBlueLight,
      ),
      overflow: isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
    );
    final customBadge = viewModel.settings.customTargetWaterMl != null
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: colors.slateBlueMuted,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: colors.slateBlue.withValues(alpha: 0.4)),
            ),
            child: Text(
              'custom target',
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.slateBlue,
              ),
            ),
          )
        : null;
    final percentBadge = AnimatedContainer(
      duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.slateBlueMuted,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
      ),
      child: AnimatedSwitcher(
        duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 200),
        transitionBuilder: (child, animation) =>
            FadeTransition(opacity: animation, child: child),
        child: Text(
          '$percentage%',
          key: ValueKey<int>(percentage),
          style: AppTypography.mono(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.slateBlue,
          ),
        ),
      ),
    );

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
              Text(
                'today',
                style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
              ),
              Flexible(
                child: Text(
                  '${viewModel.remainingMl} ml left',
                  style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isLargeText)
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  intakeText,
                  ?customBadge,
                  percentBadge,
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(child: intakeText),
                      if (customBadge != null) ...[
                        const SizedBox(width: 6),
                        customBadge,
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                percentBadge,
              ],
            ),
          const SizedBox(height: 8),
          MonochromeFillBar(
            progress: viewModel.progressFraction,
            fillColor: colors.slateBlue,
            height: 8,
            semanticLabel: 'Today hydration progress',
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Icons.calculate_outlined, size: 14, color: colors.textTertiary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    viewModel.settings.customTargetWaterMl != null
                        ? 'custom goal · formula was ${viewModel.settings.computedDailyTargetMl} ml (${viewModel.settings.bodyWeightKg.round()}kg · ${viewModel.settings.calorieTarget} kcal)'
                        : '${viewModel.settings.bodyWeightKg.round()}kg · ${viewModel.settings.calorieTarget} kcal',
                    style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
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
