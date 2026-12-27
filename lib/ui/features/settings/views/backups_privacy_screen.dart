import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/focusable_surface.dart';
import '../../../core/widgets/icon_tile_badge.dart';
import '../view_models/settings_view_model.dart';

/// Calm v2 `backups & data` page keeping checksums, paste JSON, and storage stats under `advanced`.
class BackupsPrivacyScreen extends StatefulWidget {
  final SettingsViewModel viewModel;
  final VoidCallback onExportBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onConfirmClear;
  final VoidCallback? onCopyDiagnostics;

  const BackupsPrivacyScreen({
    super.key,
    required this.viewModel,
    required this.onExportBackup,
    required this.onRestoreBackup,
    required this.onConfirmClear,
    this.onCopyDiagnostics,
  });

  @override
  State<BackupsPrivacyScreen> createState() => _BackupsPrivacyScreenState();
}

class _BackupsPrivacyScreenState extends State<BackupsPrivacyScreen> {
  bool _showAdvanced = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final stats = vm.storageStats;
        final colors = AppColors.of(context);

        return Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            title: Text(
              'backups & data',
              style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _ActionRow(
                        icon: Icons.upload_file_rounded,
                        color: colors.slateBlue,
                        title: 'export backup',
                        subtitle: 'save a local copy you can keep safe',
                        onTap: widget.onExportBackup,
                      ),
                      Divider(
                        height: 6,
                        color: colors.textPrimary.withValues(alpha: 0.06),
                      ),
                      _ActionRow(
                        icon: Icons.restore_rounded,
                        color: colors.sage,
                        title: 'restore backup',
                        subtitle: 'bring back saved medicines and logs',
                        onTap: widget.onRestoreBackup,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableSurface(
                        semanticLabel: 'advanced backup details',
                        shrinkWrap: false,
                        haptic: SurfaceHaptic.selection,
                        onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                        child: Row(
                          children: [
                            Text(
                              'advanced',
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            AnimatedRotation(
                              turns: _showAdvanced ? 0.5 : 0.0,
                              duration:
                                  AppMotion.durationOf(context, AppMotion.fast),
                              curve: AppMotion.curve,
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AnimatedSize(
                        duration: AppMotion.durationOf(context, AppMotion.medium),
                        curve: AppMotion.curve,
                        alignment: Alignment.topCenter,
                        child: !_showAdvanced
                            ? const SizedBox(width: double.infinity, height: 0)
                            : Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'records: ${stats['totalRecords'] ?? 0} · size: ${stats['estimatedKb'] ?? 0} kb',
                                      style: AppTypography.mono(
                                        fontSize: 11.5,
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'backups include a sha-256 check so damaged files are rejected before anything is overwritten.',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: colors.textTertiary,
                                      ),
                                    ),
                                    if (widget.onCopyDiagnostics != null) ...[
                                      const SizedBox(height: 10),
                                      FocusableSurface(
                                        semanticLabel: 'copy sync diagnostics',
                                        shrinkWrap: false,
                                        haptic: SurfaceHaptic.selection,
                                        borderRadius: BorderRadius.circular(10),
                                        decoration: BoxDecoration(
                                          color: colors.surfaceElevated,
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        onTap: widget.onCopyDiagnostics,
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.content_copy_rounded,
                                              size: 15,
                                              color: colors.textSecondary,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'copy sync diagnostics',
                                                style: AppTypography.bodySmall.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.textPrimary,
                                                ),
                                              ),
                                            ),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 16,
                                              color: colors.textTertiary,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.alertRed,
                      minimumSize: const Size(48, 38),
                    ),
                    onPressed: widget.onConfirmClear,
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: Text(
                      'erase all local data',
                      style: AppTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.alertRed,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: title,
      shrinkWrap: false,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconTileBadge(icon: icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.bodyMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11.5,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 18, color: colors.textTertiary),
        ],
      ),
    );
  }
}
