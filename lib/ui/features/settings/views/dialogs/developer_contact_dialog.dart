import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows developer contact info and one-tap anonymous system diagnostics clipboard export.
void showDeveloperContactDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
}) {
  String? inlineStatus;
  var inlineError = false;

  showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final colors = AppColors.of(ctx);
          return ListenableBuilder(
            listenable: viewModel,
            builder: (ctx, _) {
              final busy = viewModel.isBuildingDiagnostics;
              return ClinicalDialogScaffold(
                icon: Icons.support_agent_outlined,
                iconColor: colors.slateBlueLight,
                iconBackgroundColor: colors.slateBlueMuted.withValues(
                  alpha: 0.25,
                ),
                title: 'contact & support',
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'maintainer details:',
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppMetadata.maintainerName,
                            style: AppTypography.mono(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'contact: ${AppMetadata.supportEmail}',
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              color: colors.slateBlueLight,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'github: ${AppMetadata.githubUrl}',
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'issue reporting:',
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Found a bug or need a feature? Click below to copy a complete anonymous system diagnostics report to your clipboard to paste into an email or GitHub issue.',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 13,
                        height: 1.45,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TactilePressable(
                      semanticLabel: 'Copy diagnostic report',
                      onTap: busy
                          ? null
                          : () async {
                              final report = await viewModel
                                  .buildDiagnosticsReport();
                              final err = await viewModel.copyToClipboard(
                                report,
                              );
                              if (!ctx.mounted) return;
                              setDialogState(() {
                                inlineError = err != null;
                                inlineStatus = err == null
                                    ? 'diagnostic report copied to clipboard!'
                                    : 'clipboard error: $err';
                              });
                            },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: busy ? colors.border : colors.slateBlue,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.copy,
                              size: 16,
                              color: colors.slateBlueLight,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                busy
                                    ? 'preparing diagnostics...'
                                    : 'copy diagnostic report',
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.mono(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colors.slateBlueLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (inlineStatus != null) ...[
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          inlineStatus!,
                          style: AppTypography.mono(
                            fontSize: 12,
                            color: inlineError ? colors.alertRed : colors.sage,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.slateBlue,
                      foregroundColor: colors.onPrimary,
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'close',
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
        },
      );
    },
  );
}
