import 'package:material_ui/material_ui.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';
import 'vibration_scope.dart';

/// Monochrome accessible snackbar feedback utility with live-region announcement.
class AppFeedback {
  static void showToast(
    BuildContext context,
    String message, {
    VibrationService? vibrationService,
  }) {
    show(context, message: message, vibrationService: vibrationService);
  }

  static void show(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    Color? accentColor,
    Duration? duration,
    VibrationService? vibrationService,
  }) {
    final resolvedVibration =
        vibrationService ?? VibrationScope.maybeOf(context);
    resolvedVibration?.success();

    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
    if (scaffoldMessenger == null) return;

    final colors = AppColors.of(context);
    final effectiveAccent = accentColor ?? colors.slateBlue;
    final hasAction = actionLabel != null && onAction != null;
    final effectiveDuration =
        duration ?? Duration(seconds: hasAction ? 7 : 3);

    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: colors.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: accentColor ?? colors.border, width: 1),
          borderRadius: BorderRadius.circular(3),
        ),
        duration: effectiveDuration,
        content: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: effectiveAccent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  message.toLowerCase(),
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
            if (hasAction) ...[
              const SizedBox(width: 8),
              FocusableSurface(
                semanticLabel: actionLabel,
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  scaffoldMessenger.hideCurrentSnackBar();
                  resolvedVibration?.selection();
                  onAction();
                },
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  actionLabel.toLowerCase(),
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: effectiveAccent,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
