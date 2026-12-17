import 'package:flutter/material.dart';
import '../../../../../data/services/biometric_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/compact_switch.dart';
import '../../view_models/settings_view_model.dart';
import 'settings_section_card.dart';

/// Offline SQLite storage stats, biometric gate switch, backup export/restore, and data wipe.
class SettingsVaultSection extends StatelessWidget {
  final SettingsViewModel viewModel;
  final BiometricService biometricService;
  final VoidCallback onExportBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onConfirmClear;

  const SettingsVaultSection({
    super.key,
    required this.viewModel,
    required this.biometricService,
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'vault',
                  style: AppTypography.headlineSmall.copyWith(color: colors.textPrimary),
                ),
              ),
              Text(
                '$kb kb · $total records',
                style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'sqlite · 100% offline local storage with sha-256 backup verification',
            style: AppTypography.mono(fontSize: 12, color: colors.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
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
                      style: AppTypography.mono(fontSize: 12, color: colors.textTertiary),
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
                  if (val) {
                    final result = await biometricService.authenticateWithStatus(
                      reason: 'enable biometric vault lock',
                    );
                    if (!result.success) {
                      if (context.mounted) {
                        AppFeedback.showToast(
                          context,
                          result.message ?? 'biometric authentication failed',
                        );
                      }
                      return;
                    }
                  }
                  await viewModel.updateSettings(s.copyWith(biometricLockEnabled: val));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SettingsActionButton(
                  label: 'export',
                  onTap: onExportBackup,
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
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onConfirmClear,
                borderRadius: BorderRadius.circular(6),
                focusColor: colors.borderFocused.withValues(alpha: 0.25),
                child: Ink(
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.alertRed.withValues(alpha: 0.5)),
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    child: Text(
                      'clear all data',
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.alertRed,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
