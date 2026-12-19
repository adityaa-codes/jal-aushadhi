import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../view_models/water_view_model.dart';

/// Renders a single scheduled hydration row with action controls and status badges.
class WaterCadenceSlotRow extends StatelessWidget {
  final CadenceSlot slot;
  final VoidCallback? onLog;
  final VoidCallback? onUnlog;

  const WaterCadenceSlotRow({
    super.key,
    required this.slot,
    required this.onLog,
    required this.onUnlog,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ml = '${slot.recommendedMl}ml';
    final loggedTime = slot.matchedLog != null
        ? DateFormat('HH:mm').format(slot.matchedLog!.timestamp)
        : null;

    final Widget actionWidget;
    if (slot.isLogged) {
      actionWidget = FocusableSurface(
        semanticLabel: 'Unlog ${slot.label}, $ml at ${slot.scheduledTime}',
        onTap: onUnlog,
        borderRadius: BorderRadius.circular(4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.slateBlueMuted,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.slateBlue),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check, size: 12, color: colors.slateBlue),
            if (loggedTime != null) ...[
              const SizedBox(width: 4),
              Text(
                loggedTime,
                style: AppTypography.mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.slateBlue,
                ),
              ),
            ],
          ],
        ),
      );
    } else if (slot.recommendedMl <= 0) {
      actionWidget = Semantics(
        label: '${slot.label} already satisfied at ${slot.scheduledTime}',
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.border),
          ),
          child: Text(
            'goal met',
            style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
          ),
        ),
      );
    } else if (slot.isMissed) {
      actionWidget = FocusableSurface(
        semanticLabel:
            'Missed ${slot.label}, $ml at ${slot.scheduledTime}. Tap to log retroactively',
        onTap: onLog,
        borderRadius: BorderRadius.circular(4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          'missed',
          style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
        ),
      );
    } else {
      final currentFgColor = isDark ? colors.background : colors.onPrimary;
      actionWidget = FocusableSurface(
        semanticLabel:
            '${slot.isCatchUp ? "Catch-up" : "Log"} ${slot.label}, $ml at ${slot.scheduledTime}',
        onTap: onLog,
        borderRadius: BorderRadius.circular(4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: slot.isCurrent ? colors.slateBlue : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: slot.isCurrent ? colors.slateBlue : colors.border,
          ),
        ),
        child: Text(
          slot.isCatchUp ? 'catch-up' : 'log',
          style: AppTypography.mono(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: slot.isCurrent ? currentFgColor : colors.slateBlue,
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: slot.isCurrent
            ? colors.slateBlueMuted.withValues(alpha: 0.25)
            : (slot.isMissed ? colors.surface : colors.surfaceElevated),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: slot.isCurrent ? colors.slateBlue : colors.border,
          width: slot.isCurrent ? 1.5 : 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final isCompact = constraints.maxWidth < 260 || textScale > 1.45;

          final timeAndAmount = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                slot.scheduledTime,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: slot.isCurrent
                      ? colors.slateBlue
                      : (slot.isMissed
                          ? colors.textTertiary
                          : colors.textSecondary),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                slot.isCatchUp ? '$ml ⚡' : ml,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: slot.isCatchUp ? FontWeight.w700 : FontWeight.w400,
                  color: slot.isCurrent
                      ? colors.slateBlue
                      : (slot.isCatchUp
                          ? colors.slateBlue
                          : colors.textTertiary),
                ),
              ),
            ],
          );

          final noteText = Text(
            slot.label,
            style: AppTypography.mono(
              fontSize: 12,
              fontWeight: slot.isCurrent ? FontWeight.w600 : FontWeight.w400,
              color: slot.isCurrent
                  ? colors.textPrimary
                  : (slot.isMissed ? colors.textTertiary : colors.textSecondary),
            ),
            overflow: TextOverflow.ellipsis,
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [MergeSemantics(child: timeAndAmount), actionWidget],
                  ),
                ),
                const SizedBox(height: 4),
                noteText,
              ],
            );
          }

          return Row(
            children: [
              MergeSemantics(child: timeAndAmount),
              const SizedBox(width: 6),
              Expanded(child: noteText),
              const SizedBox(width: 6),
              actionWidget,
            ],
          );
        },
      ),
    );
  }
}

/// Visual separator row indicating a pre/post-meal digestion pause interval.
class WaterDigestionBufferRow extends StatelessWidget {
  final String note;

  const WaterDigestionBufferRow({super.key, required this.note});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(
              Icons.pause_circle_outline,
              size: 13,
              color: colors.textTertiary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                note,
                style: AppTypography.mono(
                  fontSize: 11.5,
                  color: colors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
