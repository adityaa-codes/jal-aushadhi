import 'package:material_ui/material_ui.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Offline SQLite storage stats, biometric gate switch, backup export/restore, and data wipe.
class SettingsVaultSection extends StatelessWidget {
  final SettingsViewModel viewModel;
  final VoidCallback onExportBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onConfirmClear;

  const SettingsVaultSection({
    super.key,
    required this.viewModel,
    required this.onExportBackup,
    required this.onRestoreBackup,
    required this.onConfirmClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final stats = viewModel.storageStats;
    final total = stats['totalRecords'] ?? 0;
    final kb = stats['estimatedKb'] ?? 0;
    final s = viewModel.settings;

    return SettingsSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'vault',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$kb kb · $total records',
                  style: AppTypography.mono(
                    fontSize: 12,
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'sqlite · 100% offline local storage with sha-256 backup verification',
            style: AppTypography.mono(
              fontSize: 12,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          MergeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'biometric lock',
                        style: AppTypography.mono(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'fingerprint / face ID vault unlock',
                        style: AppTypography.mono(
                          fontSize: 12,
                          color: colors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CompactSwitch(
                  semanticLabel: 'biometric lock',
                  value: s.biometricLockEnabled,
                  activeThumbColor: colors.sage,
                  activeTrackColor: colors.sageMuted,
                  onChanged: (val) async {
                    final res = await viewModel.toggleBiometricLock(val);
                    if (!res.ok && context.mounted && res.message != null) {
                      AppFeedback.showToast(context, res.message!);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SettingsActionButton(
                  label: 'export',
                  onTap: viewModel.isExportingBackup ? null : onExportBackup,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SettingsActionButton(
                  label: 'restore',
                  onTap: onRestoreBackup,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FocusableSurface(
              semanticLabel: 'clear all data',
              shrinkWrap: false,
              onTap: viewModel.isClearingData ? null : onConfirmClear,
              borderRadius: BorderRadius.circular(6),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: colors.alertRed),
              ),
              child: Text(
                'clear all data',
                style: AppTypography.mono(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: viewModel.isClearingData
                      ? colors.textTertiary
                      : colors.alertRed,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
