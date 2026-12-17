import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Ultra-minimal Gen Z brutalist toast/snackbar feedback utility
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

    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: AppColors.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: accentColor ?? AppColors.border, width: 1),
          borderRadius: BorderRadius.circular(3),
        ),
        duration: duration,
        content: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: accentColor ?? AppColors.slateBlue,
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
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  scaffoldMessenger.hideCurrentSnackBar();
                  HapticFeedback.mediumImpact();
                  onAction();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    actionLabel.toLowerCase(),
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accentColor ?? AppColors.slateBlue,
                    ),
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
