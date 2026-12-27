import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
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
                iconBackgroundColor: colors.slateBlueMuted,
                title: 'contact & support',
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'maintainer details',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppMetadata.maintainerName.toLowerCase(),
                            style: AppTypography.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppMetadata.supportEmail.toLowerCase(),
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              color: colors.slateBlueLight,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            AppMetadata.githubUrl.toLowerCase(),
                            style: AppTypography.mono(
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'issue reporting',
                      style: AppTypography.sans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'found a bug or need a feature? copy an anonymous system diagnostics report to paste into an email or github issue.',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 13,
                        height: 1.45,
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FocusableSurface(
                      shrinkWrap: false,
                      semanticLabel: 'Copy diagnostic report',
                      haptic: SurfaceHaptic.selection,
                      borderRadius: BorderRadius.circular(12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: busy
                            ? colors.surfaceElevated
                            : colors.slateBlueMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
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
                                    ? 'diagnostic report copied to clipboard'
                                    : 'clipboard error: $err';
                              });
                            },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: busy
                                ? colors.textTertiary
                                : colors.slateBlueLight,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              busy
                                  ? 'preparing diagnostics...'
                                  : 'copy diagnostic report',
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.sans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: busy
                                    ? colors.textTertiary
                                    : colors.slateBlueLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (inlineStatus != null) ...[
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: inlineError
                                ? colors.alertRedMuted
                                : colors.sageMuted,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            inlineStatus!.toLowerCase(),
                            style: AppTypography.sans(
                              fontSize: 12,
                              color:
                                  inlineError ? colors.alertRed : colors.sage,
                            ),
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
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'close',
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
        },
      );
    },
  );
}
