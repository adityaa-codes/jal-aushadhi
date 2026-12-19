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
                      color: colors.textPrimary,
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        inlineError!,
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.alertRed,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: isWiping ? null : () => Navigator.pop(ctx),
                  child: Text(
                    'cancel',
                    style: AppTypography.mono(
                      fontSize: 13,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.alertRed,
                    foregroundColor: colors.onPrimary,
                    minimumSize: const Size(48, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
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
                          style: AppTypography.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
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
