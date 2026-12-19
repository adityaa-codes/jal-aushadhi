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
        iconBackgroundColor: colors.slateBlueMuted.withValues(alpha: 0.25),
        title: 'alarm reliability',
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'oem battery optimization rules:',
              style: AppTypography.mono(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'aggressive background killer operating systems (xiaomi hyperos/miui, samsung oneui, oneplus coloros) terminate timers when the screen is locked.',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 13,
                height: 1.45,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                'recommended steps:\n'
                '1. open settings > apps > jal-aushadhi\n'
                '2. tap battery > choose "unrestricted"\n'
                '3. enable "allow background autostart"\n'
                '4. lock jal-aushadhi in recent apps drawer',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  height: 1.5,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'close',
              style: AppTypography.mono(
                fontSize: 13,
                color: colors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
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
              style: AppTypography.mono(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colors.onPrimary,
              ),
            ),
          ),
        ],
      );
    },
  );
}
