import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows confirmation dialog before wiping all vault records and returning to onboarding.
void showConfirmClearDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
  required VoidCallback onCleared,
}) {
  var isWiping = false;
  String? inlineError;

  showDialog<void>(
    context: context,
    barrierDismissible: !isWiping,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          return PopScope(
            canPop: !isWiping,
            child: ClinicalDialogScaffold(
              icon: Icons.delete_forever_outlined,
              iconColor: colors.alertRed,
              iconBackgroundColor: colors.alertRedMuted,
              title: 'clear all data',
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'permanently wipes all medicine prescriptions, intake logs, and settings, returning to initial setup. are you sure?',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 13.5,
                      height: 1.45,
                      color: colors.textSecondary,
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: colors.alertRedMuted,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          inlineError!.toLowerCase(),
                          style: AppTypography.sans(
                            fontSize: 12,
                            color: colors.alertRed,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isWiping ? null : () => Navigator.pop(ctx),
                  child: Text(
                    'cancel',
                    style: AppTypography.sans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.alertRed,
                    foregroundColor: colors.onPrimary,
                  ),
                  onPressed: isWiping
                      ? null
                      : () async {
                          setDialogState(() {
                            isWiping = true;
                            inlineError = null;
                          });
                          final result = await viewModel
                              .authenticateAndClearAllData();
                          if (!ctx.mounted) return;
                          if (!result.ok) {
                            setDialogState(() {
                              isWiping = false;
                              inlineError = result.error;
                            });
                            return;
                          }
                          Navigator.pop(ctx);
                          onCleared();
                        },
                  child: isWiping
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            semanticsLabel: 'Clearing vault data',
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colors.onPrimary,
                            ),
                          ),
                        )
                      : Text(
                          'clear everything',
                          style: AppTypography.sans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onPrimary,
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
