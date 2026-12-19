import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../../../domain/models/dose_log.dart';
import '../../../domain/models/medicine.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_feedback.dart';
import 'dose_toggle_group.dart';

/// Extracts recorded snooze duration in minutes from [notes], defaulting to [fallback].
int parseSnoozeMinutes(String? notes, {int fallback = 15}) {
  if (notes == null || notes.isEmpty) return fallback;
  final match = RegExp(r'(\d+)\s*m').firstMatch(notes);
  final parsed = match != null ? int.tryParse(match.group(1)!) : null;
  return (parsed != null && parsed > 0) ? parsed : fallback;
}

/// Displays consistent snackbar feedback after logging, updating, or clearing a dose.
void showDoseActionFeedback(
  BuildContext context,
  Medicine medicine,
  DoseLog? newStatus,
) {
  final colors = AppColors.of(context);
  final snoozeMin = parseSnoozeMinutes(newStatus?.notes);
  final message = newStatus == null
      ? '↺ ${medicine.name} cleared'
      : (newStatus.action == 'taken'
          ? '✓ ${medicine.name} taken'
          : (newStatus.action == 'snooze'
              ? '⏰ ${medicine.name} snoozed (+${snoozeMin}m)'
              : '✕ ${medicine.name} skipped'));

  AppFeedback.show(
    context,
    message: message,
    accentColor: newStatus?.action == 'taken' ? colors.sage : colors.alertAmber,
  );
}

/// Reusable prescription dose card shared by the Dashboard and Medicine Locker screens.
class MedicineDoseCard extends StatelessWidget {
  final Medicine medicine;
  final DoseLog? status;
  final ValueChanged<String> onToggleDose;
  final Widget? headerTrailing;
  final Widget? extraTitleBadge;
  final Widget? footer;
  final bool showStatusChip;
  final bool emphasizeCriticalBorder;
  final EdgeInsetsGeometry padding;
  final double marginBottom;

  const MedicineDoseCard({
    super.key,
    required this.medicine,
    required this.status,
    required this.onToggleDose,
    this.headerTrailing,
    this.extraTitleBadge,
    this.footer,
    this.showStatusChip = true,
    this.emphasizeCriticalBorder = true,
    this.padding = const EdgeInsets.all(12),
    this.marginBottom = 8,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isTaken = status?.action == 'taken';
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final isLargeText = textScale > 1.35;

    final titleWrap = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '${medicine.name} ${medicine.dosage}${medicine.unit}',
          style: AppTypography.mono(
            fontSize: 14,
            fontWeight: emphasizeCriticalBorder ? FontWeight.w600 : FontWeight.w700,
            color: isTaken && emphasizeCriticalBorder
                ? colors.sage
                : colors.textPrimary,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
        ),
        if (medicine.isCritical)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: colors.alertRedMuted,
              border: Border.all(color: colors.alertRed.withValues(alpha: 0.6)),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              'critical',
              style: AppTypography.mono(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.alertRed,
              ),
            ),
          ),
        ?extraTitleBadge,
      ],
    );

    Color borderColor;
    if (isTaken) {
      borderColor = colors.sage;
    } else if (emphasizeCriticalBorder && medicine.isCritical) {
      borderColor = colors.alertRed.withValues(alpha: 0.8);
    } else if (medicine.isLowStock) {
      borderColor = colors.alertAmber.withValues(alpha: emphasizeCriticalBorder ? 0.7 : 0.5);
    } else {
      borderColor = colors.border;
    }

    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      margin: EdgeInsets.only(bottom: marginBottom),
      padding: padding,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isLargeText && headerTrailing != null)
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  titleWrap,
                  headerTrailing!,
                ],
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: titleWrap),
                if (headerTrailing != null) ...[
                  const SizedBox(width: 8),
                  headerTrailing!,
                ],
              ],
            ),
          const SizedBox(height: 3),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${medicine.scheduledTime} · ${medicine.foodTiming}',
                    style: AppTypography.mono(
                      fontSize: emphasizeCriticalBorder ? 12 : 12.5,
                      color: colors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showStatusChip && status != null) ...[
                  const SizedBox(width: 6),
                  Semantics(
                    label: status!.action == 'taken'
                        ? 'Taken at ${DateFormat('HH:mm').format(status!.timestamp)}'
                        : (status!.action == 'snooze'
                            ? 'Snoozed for ${parseSnoozeMinutes(status!.notes)} minutes'
                            : 'Skipped'),
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: status!.action == 'taken'
                            ? colors.sageMuted
                            : (status!.action == 'snooze'
                                ? colors.alertAmberMuted
                                : colors.surfaceElevated),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        status!.action == 'taken'
                            ? '✓ ${DateFormat('HH:mm').format(status!.timestamp)}'
                            : (status!.action == 'snooze'
                                ? '⏰ +${parseSnoozeMinutes(status!.notes)}m'
                                : '✕ skipped'),
                        style: AppTypography.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: status!.action == 'taken'
                              ? colors.sage
                              : (status!.action == 'snooze'
                                  ? colors.alertAmber
                                  : colors.textTertiary),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          DoseToggleGroup(
            currentAction: status?.action,
            medicineName: medicine.name,
            onToggle: onToggleDose,
          ),
          if (footer != null) ...[
            const SizedBox(height: 10),
            footer!,
          ],
        ],
      ),
    );
  }
}
