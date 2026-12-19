import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/offline_badge.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows the in-app offline privacy declaration dialog.
void showPrivacyPolicyDialog(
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
          return ClinicalDialogScaffold(
            icon: Icons.shield_outlined,
            iconColor: colors.slateBlueLight,
            iconBackgroundColor: colors.slateBlueMuted.withValues(alpha: 0.25),
            title: 'offline privacy policy',
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OfflineBadge(
                      text: '0 bytes uploaded',
                      dotColor: colors.sage,
                    ),
                    OfflineBadge(
                      text: '100% local-first',
                      dotColor: colors.slateBlue,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const ClinicalDialogParagraph(
                  title: '1. ZERO DATA COLLECTION',
                  body:
                      'Jal-Aushadhi does not collect, transmit, share, or monetize any user data. 0 bytes of network traffic are generated. We operate zero cloud servers, zero analytics trackers, and zero third-party advertising SDKs.',
                ),
                const ClinicalDialogParagraph(
                  title: '2. 100% ON-DEVICE STORAGE',
                  body:
                      'All medication prescriptions, intake logs, hydration records, and personal body metrics are stored exclusively on your device in an OS-sandboxed SQLite database (jal_aushadhi.db).',
                ),
                const ClinicalDialogParagraph(
                  title: '3. BIOMETRIC SECURITY',
                  body:
                      'When Biometric Vault Lock is enabled, access is gated through your hardware Secure Enclave or Android BiometricPrompt. Your biometric credentials never leave the OS hardware layer.',
                ),
                const ClinicalDialogParagraph(
                  title: '4. SOVEREIGNTY & DELETION',
                  body:
                      'You own your data completely. You can export a plaintext JSON vault backup verified with a SHA-256 integrity checksum at any time or permanently wipe all records via "Clear All Data".',
                ),
                const ClinicalDialogParagraph(
                  title: '5. PERMISSIONS TRANSPARENCY',
                  body:
                      '• Notifications / Exact Alarms: Required strictly to trigger scheduled dose & hydration reminders on time.\n• Biometrics: Used strictly to authenticate vault access.\n• Vibration: Provides tactile haptic feedback upon logging doses.',
                ),
                ClinicalDialogParagraph(
                  title: '6. PUBLIC POLICY URL (CLOUDFLARE PAGES)',
                  body:
                      'Hosted for store compliance and public auditability at:\n${AppMetadata.privacyPolicyUrl}',
                ),
                if (inlineStatus != null) ...[
                  const SizedBox(height: 6),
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
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () async {
                  final err = await viewModel.copyToClipboard(
                    'Jal-Aushadhi Privacy Policy: 100% Offline, Zero Telemetry, Pure Local SQLite Storage. No data is ever collected or transmitted. Public URL: ${AppMetadata.privacyPolicyUrl}',
                  );
                  if (!ctx.mounted) return;
                  setDialogState(() {
                    inlineError = err != null;
                    inlineStatus = err == null
                        ? 'privacy summary & cloudflare url copied!'
                        : 'clipboard error: $err';
                  });
                },
                child: Text(
                  'copy url & summary',
                  style: AppTypography.mono(
                    fontSize: 13,
                    color: colors.slateBlueLight,
                    fontWeight: FontWeight.w600,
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
}
