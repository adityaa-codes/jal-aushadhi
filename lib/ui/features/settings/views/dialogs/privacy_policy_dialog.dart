import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/offline_badge.dart';
import '../../view_models/settings_view_model.dart';
import 'clinical_dialog_scaffold.dart';

/// Shows the in-app offline and Partner Mode privacy disclosure dialog.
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
            title: 'privacy policy',
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OfflineBadge(
                      text: 'offline by default',
                      dotColor: colors.sage,
                    ),
                    OfflineBadge(
                      text: 'partner mode opt-in',
                      dotColor: colors.slateBlue,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const ClinicalDialogParagraph(
                  title: '1. OFFLINE MODE (DEFAULT)',
                  body:
                      'By default Jal-Aushadhi runs 100% locally in an OS-sandboxed SQLite database (jal_aushadhi.db) with zero network traffic, zero accounts, zero analytics trackers, and zero ad SDKs.',
                ),
                const ClinicalDialogParagraph(
                  title: '2. OPT-IN PARTNER / ONLINE MODE',
                  body:
                      'When you explicitly enable Partner Mode with an email and password, medication schedules, dose logs, water logs, and hydration profiles sync over HTTPS/TLS to Cloudflare Workers and Cloudflare D1 so linked partners can view logs, track water schedules, propose or apply edits, and receive alerts. Emails are not verified by an email provider. Data is encrypted in transit and at rest by the platform, not end-to-end encrypted. Device-local theme, sound, haptics, and biometric preferences are never uploaded.',
                ),
                const ClinicalDialogParagraph(
                  title: '3. PUSH WAKEUPS & RETENTION',
                  body:
                      'Background alerts use Firebase Cloud Messaging (FCM) strictly for opaque wakeup IDs containing zero medicine names or dosages. Server logs are kept 18 months rolling and delivered alerts 30 days. You can export JSON or permanently delete your cloud account at any time. Save your one-time recovery code at signup; losing both password and recovery code has no backdoor recovery.',
                ),
                const ClinicalDialogParagraph(
                  title: '4. BIOMETRIC SECURITY & BACKUPS',
                  body:
                      'Biometric Vault Lock uses OS hardware biometrics (local_auth) and hides sensitive partner details on lock screens by default. Local JSON backups carry a SHA-256 integrity checksum (plaintext, not encrypted) and exclude auth tokens, sync queues, and partner mirrors.',
                ),
                const ClinicalDialogParagraph(
                  title: '5. PERMISSIONS TRANSPARENCY',
                  body:
                      '• Internet / Network State: Used strictly when opt-in Partner Mode is enabled.\n• Notifications / Exact Alarms: Triggers scheduled dose, hydration, and opt-in partner alerts.\n• Biometrics: Authenticates optional vault lock.\n• Vibration: Tactile haptic feedback on actions.',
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
                    'Jal-Aushadhi Privacy Policy: Offline by default (local SQLite, zero telemetry). Optional Partner Mode requires internet and syncs regimens/logs to Cloudflare D1 with opaque FCM wakeups. Public URL: ${AppMetadata.privacyPolicyUrl}',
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
