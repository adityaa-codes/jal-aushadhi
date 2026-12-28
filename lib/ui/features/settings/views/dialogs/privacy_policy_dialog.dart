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
          final isOfflineOnly = AppMetadata.isOfflineOnly;
          return ClinicalDialogScaffold(
            icon: Icons.shield_outlined,
            iconColor: colors.slateBlueLight,
            iconBackgroundColor: colors.slateBlueMuted,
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
                      text: isOfflineOnly ? 'offline only' : 'offline by default',
                      dotColor: colors.sage,
                    ),
                    if (!isOfflineOnly)
                      OfflineBadge(
                        text: 'partner mode opt-in',
                        dotColor: colors.slateBlue,
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                ClinicalDialogParagraph(
                  title: isOfflineOnly
                      ? '1. offline storage'
                      : '1. offline mode (default)',
                  body:
                      'by default jal-aushadhi runs 100% locally in an os-sandboxed sqlite database (jal_aushadhi.db) with zero network traffic, zero accounts, zero analytics trackers, and zero ad sdks.',
                ),
                if (isOfflineOnly) ...[
                  const ClinicalDialogParagraph(
                    title: '2. zero network access',
                    body:
                        'this offline build removes internet permission, partner sharing, and push messaging dependencies completely. all schedules, dose logs, hydration records, and preferences stay on this phone.',
                  ),
                  const ClinicalDialogParagraph(
                    title: '3. biometric security & backups',
                    body:
                        'biometric vault lock uses os hardware biometrics (local_auth). local json backups carry a sha-256 integrity checksum (plaintext, not encrypted).',
                  ),
                  const ClinicalDialogParagraph(
                    title: '4. permissions transparency',
                    body:
                        '• notifications / exact alarms: triggers scheduled dose and hydration alerts.\n• biometrics: authenticates optional vault lock.\n• vibration: tactile haptic feedback on actions.',
                  ),
                  ClinicalDialogParagraph(
                    title: '5. public policy url (cloudflare pages)',
                    body:
                        'hosted for store compliance and public auditability at:\n${AppMetadata.privacyPolicyUrl}',
                  ),
                ] else ...[
                  const ClinicalDialogParagraph(
                    title: '2. opt-in partner / online mode',
                    body:
                        'when you explicitly enable partner mode with an email and password, medication schedules, dose logs, water logs, and hydration profiles sync over https/tls to cloudflare workers and cloudflare d1 so linked partners can view logs, track water schedules, propose or apply edits, and receive alerts. emails are not verified by an email provider. data is encrypted in transit and at rest by the platform, not end-to-end encrypted. device-local theme, sound, haptics, and biometric preferences are never uploaded.',
                  ),
                  const ClinicalDialogParagraph(
                    title: '3. push wakeups & retention',
                    body:
                        'background alerts use firebase cloud messaging (fcm) strictly for opaque wakeup ids containing zero medicine names or dosages. server logs are kept 18 months rolling and delivered alerts 30 days. you can export json or permanently delete your cloud account at any time. save your one-time recovery code at signup; losing both password and recovery code has no backdoor recovery.',
                  ),
                  const ClinicalDialogParagraph(
                    title: '4. biometric security & backups',
                    body:
                        'biometric vault lock uses os hardware biometrics (local_auth) and hides sensitive partner details on lock screens by default. local json backups carry a sha-256 integrity checksum (plaintext, not encrypted) and exclude auth tokens, sync queues, and partner mirrors.',
                  ),
                  const ClinicalDialogParagraph(
                    title: '5. permissions transparency',
                    body:
                        '• internet / network state: used strictly when opt-in partner mode is enabled.\n• notifications / exact alarms: triggers scheduled dose, hydration, and opt-in partner alerts.\n• biometrics: authenticates optional vault lock.\n• vibration: tactile haptic feedback on actions.',
                  ),
                  ClinicalDialogParagraph(
                    title: '6. public policy url (cloudflare pages)',
                    body:
                        'hosted for store compliance and public auditability at:\n${AppMetadata.privacyPolicyUrl}',
                  ),
                ],
                if (inlineStatus != null) ...[
                  const SizedBox(height: 6),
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
                          color: inlineError ? colors.alertRed : colors.sage,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  final summary = isOfflineOnly
                      ? 'Jal-Aushadhi Privacy Policy (offline build): 100% local SQLite, zero network permission, zero telemetry. Public URL: ${AppMetadata.privacyPolicyUrl}'
                      : 'Jal-Aushadhi Privacy Policy: Offline by default (local SQLite, zero telemetry). Optional Partner Mode requires internet and syncs regimens/logs to Cloudflare D1 with opaque FCM wakeups. Public URL: ${AppMetadata.privacyPolicyUrl}';
                  final err = await viewModel.copyToClipboard(summary);
                  if (!ctx.mounted) return;
                  setDialogState(() {
                    inlineError = err != null;
                    inlineStatus = err == null
                        ? 'privacy summary & cloudflare url copied'
                        : 'clipboard error: $err';
                  });
                },
                child: Text(
                  'copy url & summary',
                  style: AppTypography.sans(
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
}
