import 'package:material_ui/material_ui.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';
import 'vibration_scope.dart';

/// Optional quick choice chip displayed inside a toast (e.g. skip reasons or snooze helper).
class FeedbackChipAction {
  final String label;
  final VoidCallback onTap;

  const FeedbackChipAction({required this.label, required this.onTap});
}

/// Distinguishes celebratory completions from neutral ticks when showing feedback.
enum FeedbackHaptic { success, selection, none }

/// Calm tonal floating toast with icon badge, live-region announcement, undo, and inline chip actions.
class AppFeedback {
  static void showToast(
    BuildContext context,
    String message, {
    IconData? icon,
    FeedbackHaptic haptic = FeedbackHaptic.selection,
    VibrationService? vibrationService,
  }) {
    show(
      context,
      message: message,
      icon: icon,
      haptic: haptic,
      vibrationService: vibrationService,
    );
  }

  static void show(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    String? secondaryActionLabel,
    VoidCallback? onSecondaryAction,
    List<FeedbackChipAction> chips = const [],
    IconData? icon,
    Color? accentColor,
    Duration? duration,
    FeedbackHaptic haptic = FeedbackHaptic.success,
    VibrationService? vibrationService,
  }) {
    final resolvedVibration =
        vibrationService ?? VibrationScope.maybeOf(context);
    switch (haptic) {
      case FeedbackHaptic.success:
        resolvedVibration?.success();
      case FeedbackHaptic.selection:
        resolvedVibration?.selection();
      case FeedbackHaptic.none:
        break;
    }

    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
    if (scaffoldMessenger == null) return;

    final colors = AppColors.of(context);
    final effectiveAccent = accentColor ?? colors.slateBlue;
    final hasAction = actionLabel != null && onAction != null;
    final hasSecondary =
        secondaryActionLabel != null && onSecondaryAction != null;
    final hasChips = chips.isNotEmpty;
    final effectiveDuration = duration ??
        Duration(seconds: (hasAction || hasChips || hasSecondary) ? 7 : 3);

    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: colors.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: (accentColor ?? colors.textPrimary).withValues(alpha: 0.14),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        duration: effectiveDuration,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null)
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: effectiveAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, size: 14, color: effectiveAccent),
                  )
                else
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: effectiveAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 9),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      message.toLowerCase(),
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
                if (hasSecondary) ...[
                  const SizedBox(width: 6),
                  FocusableSurface(
                    semanticLabel: secondaryActionLabel,
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      scaffoldMessenger.hideCurrentSnackBar();
                      resolvedVibration?.selection();
                      onSecondaryAction();
                    },
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      secondaryActionLabel.toLowerCase(),
                      style: AppTypography.sans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ],
                if (hasAction) ...[
                  const SizedBox(width: 6),
                  FocusableSurface(
                    semanticLabel: actionLabel,
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      scaffoldMessenger.hideCurrentSnackBar();
                      resolvedVibration?.selection();
                      onAction();
                    },
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                    decoration: BoxDecoration(
                      color: effectiveAccent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      actionLabel.toLowerCase(),
                      style: AppTypography.sans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: effectiveAccent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (hasChips) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: chips
                    .map(
                      (chip) => FocusableSurface(
                        semanticLabel: chip.label,
                        borderRadius: BorderRadius.circular(999),
                        onTap: () {
                          scaffoldMessenger.hideCurrentSnackBar();
                          resolvedVibration?.selection();
                          chip.onTap();
                        },
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          chip.label.toLowerCase(),
                          style: AppTypography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
