import 'package:flutter/material.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Monochrome accessible snackbar feedback utility with live-region announcement.
class AppFeedback {
  static void showToast(BuildContext context, String message) {
    show(context, message: message);
  }

  static void show(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    Color? accentColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    VibrationService.instance.success();

    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);
    if (scaffoldMessenger == null) return;

    final colors = AppColors.of(context);
    final effectiveAccent = accentColor ?? colors.slateBlue;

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
        duration: duration,
        content: Semantics(
          liveRegion: true,
          child: Row(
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
                child: Text(
                  message.toLowerCase(),
                  style: AppTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    scaffoldMessenger.hideCurrentSnackBar();
                    VibrationService.instance.selection();
                    onAction();
                  },
                  borderRadius: BorderRadius.circular(4),
                  focusColor: colors.borderFocused.withValues(alpha: 0.3),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: Center(
                      widthFactor: 1,
                      child: Ink(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
