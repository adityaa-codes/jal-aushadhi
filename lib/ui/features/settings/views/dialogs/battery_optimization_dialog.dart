import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows OEM battery optimization steps and an action to reschedule all active alarms.
void showBatteryOptimizationDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return ClinicalDialogScaffold(
        icon: Icons.battery_alert_outlined,
        iconColor: colors.slateBlueLight,
        iconBackgroundColor: colors.slateBlueMuted,
        title: 'alarm reliability',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'oem battery optimization rules',
              style: AppTypography.sans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'aggressive background killers on xiaomi hyperos/miui, samsung oneui, and oneplus coloros can stop timers when the screen is locked.',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 13,
                height: 1.45,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '1. open settings > apps > jal aushadhi\n'
                '2. tap battery > choose "unrestricted"\n'
                '3. turn on background autostart\n'
                '4. lock jal aushadhi in recent apps',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12.5,
                  height: 1.55,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'close',
              style: AppTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await viewModel.rescheduleAllAlarms();
              if (context.mounted) {
                AppFeedback.showToast(
                  context,
                  'rescheduled all active alarms & cadence',
                );
              }
            },
            child: Text(
              'reschedule alarms',
              style: AppTypography.sans(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
