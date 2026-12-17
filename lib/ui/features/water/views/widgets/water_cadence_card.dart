import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../domain/models/water_log.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/water_view_model.dart';

/// Displays the adaptive hydration schedule, digestion pause windows, and slot action triggers.
class WaterCadenceCard extends StatelessWidget {
  final WaterViewModel viewModel;
  final ValueChanged<CadenceSlot> onLogSlot;
  final ValueChanged<WaterLog> onUnlogSlot;

  const WaterCadenceCard({
    super.key,
    required this.viewModel,
    required this.onLogSlot,
    required this.onUnlogSlot,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final slots = viewModel.dynamicCadenceSlots;
    final s = viewModel.settings;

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
                    'schedule',
                    style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.wakeTime} - ${s.sleepTime}',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'buffer: ${s.pauseBeforeMealMinutes}m pre-meal · ${s.pauseAfterMealMinutes}m post-meal',
            style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
          ),
          const SizedBox(height: 10),
          if (viewModel.isBehindPace) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: colors.slateBlueMuted.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.slateBlue.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Text('⚡ ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADAPTIVE PACING ACTIVE',
                          style: AppTypography.labelMono.copyWith(
                            color: colors.slateBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${viewModel.remainingTargetMl}ml remaining · recalibrated across ${viewModel.activeSlotsCount} slots to guarantee 100% daily target fulfillment',
                          style: AppTypography.mono(
                            fontSize: 11,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          ...slots.map((slot) {
            if (slot.isBuffer) {
              return _DigestionBufferRow(
                note: slot.bufferLabel ?? 'meal digestion pause',
              );
            }
            return _CadenceSlotRow(
              slot: slot,
              onLog: slot.recommendedMl > 0 ? () => onLogSlot(slot) : null,
              onUnlog: slot.matchedLog != null ? () => onUnlogSlot(slot.matchedLog!) : null,
            );
          }),
        ],
      ),
    );
  }
}

class _CadenceSlotRow extends StatelessWidget {
  final CadenceSlot slot;
  final VoidCallback? onLog;
  final VoidCallback? onUnlog;

  const _CadenceSlotRow({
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

    Widget actionWidget;
    if (slot.isLogged) {
      actionWidget = Semantics(
        label: 'Unlog ${slot.label}, $ml at ${slot.scheduledTime}',
        button: true,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onUnlog,
            borderRadius: BorderRadius.circular(4),
            focusColor: colors.borderFocused.withValues(alpha: 0.25),
            child: Ink(
              decoration: BoxDecoration(
                color: colors.slateBlueMuted,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Container(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                alignment: Alignment.center,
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
              ),
            ),
          ),
        ),
      );
    } else if (slot.recommendedMl <= 0) {
      actionWidget = Semantics(
        label: '${slot.label} already satisfied at ${slot.scheduledTime}',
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
      actionWidget = TactilePressable(
        semanticLabel: 'Missed ${slot.label}, $ml at ${slot.scheduledTime}. Tap to log',
        onTap: onLog,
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
            'missed',
            style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
          ),
        ),
      );
    } else {
      final currentFgColor = isDark ? colors.background : colors.onPrimary;
      actionWidget = TactilePressable(
        semanticLabel:
            '${slot.isCatchUp ? "Catch-up" : "Log"} ${slot.label}, $ml at ${slot.scheduledTime}',
        onTap: onLog,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: slot.isCurrent
            ? colors.slateBlueMuted.withValues(alpha: 0.25)
            : (slot.isMissed ? colors.surface.withValues(alpha: 0.5) : colors.surfaceElevated),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: slot.isCurrent
              ? colors.slateBlue
              : colors.border.withValues(alpha: slot.isMissed ? 0.3 : 0.6),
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
                      : (slot.isMissed ? colors.textTertiary : colors.textSecondary),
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
                      : (slot.isCatchUp ? colors.slateBlue : colors.textTertiary),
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
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [timeAndAmount, actionWidget],
                ),
                const SizedBox(height: 4),
                noteText,
              ],
            );
          }

          return Row(
            children: [
              timeAndAmount,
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

class _DigestionBufferRow extends StatelessWidget {
  final String note;

  const _DigestionBufferRow({required this.note});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.pause_circle_outline, size: 13, color: colors.textTertiary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              note,
              style: AppTypography.mono(fontSize: 11.5, color: colors.textTertiary),
            ),
          ),
        ],
      ),
    );
  }
}
