import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../core/platform/runtime_platform.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/offline_badge.dart';
import '../../../../core/widgets/tactile_pressable.dart';
import '../../view_models/settings_view_model.dart';

/// Opens the Flutter license attribution page for Jal-Aushadhi.
void showSettingsLicensesPage(BuildContext context) {
  final colors = AppColors.of(context);
  showLicensePage(
    context: context,
    applicationName: 'jal aushadhi',
    applicationVersion: '1.0.0 (build 1)',
    applicationIcon: Container(
      width: 48,
      height: 48,
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Icon(Icons.shield_outlined, size: 28, color: colors.slateBlue),
    ),
    applicationLegalese:
        '© 2026 Jal-Aushadhi Contributors. Built with 100% offline-first principles. Released under MIT License.',
  );
}

/// Shows OEM battery optimization steps and an action to reschedule all active alarms.
void showBatteryOptimizationDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.battery_alert_outlined, size: 20, color: colors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'alarm reliability',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'oem battery optimization rules:',
                style: AppTypography.mono(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'aggressive background killer operating systems (xiaomi hyperos/miui, samsung oneui, oneplus coloros) terminate timers when the screen is locked.',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 13,
                  height: 1.45,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.surfaceElevated,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  'recommended steps:\n'
                  '1. open settings > apps > jal-aushadhi\n'
                  '2. tap battery > choose "unrestricted"\n'
                  '3. enable "allow background autostart"\n'
                  '4. lock jal-aushadhi in recent apps drawer',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    height: 1.5,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'close',
              style: AppTypography.mono(fontSize: 13, color: colors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await viewModel.rescheduleAllAlarms();
              if (context.mounted) {
                AppFeedback.showToast(context, 'rescheduled all active alarms & cadence');
              }
            },
            child: Text(
              'reschedule alarms',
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
}

/// Shows the in-app offline privacy declaration dialog.
void showPrivacyPolicyDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.shield_outlined, size: 20, color: colors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'offline privacy policy',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OfflineBadge(text: '0 bytes uploaded', dotColor: colors.sage),
                  OfflineBadge(text: '100% local-first', dotColor: colors.slateBlue),
                ],
              ),
              const SizedBox(height: 14),
              const _PolicyParagraph(
                title: '1. ZERO DATA COLLECTION',
                body:
                    'Jal-Aushadhi does not collect, transmit, share, or monetize any user data. 0 bytes of network traffic are generated. We operate zero cloud servers, zero analytics trackers, and zero third-party advertising SDKs.',
              ),
              const _PolicyParagraph(
                title: '2. 100% ON-DEVICE STORAGE',
                body:
                    'All medication prescriptions, intake logs, hydration records, and personal body metrics are stored exclusively on your device in an OS-sandboxed SQLite database (jal_aushadhi.db).',
              ),
              const _PolicyParagraph(
                title: '3. BIOMETRIC SECURITY',
                body:
                    'When Biometric Vault Lock is enabled, access is gated through your hardware Secure Enclave or Android BiometricPrompt. Your biometric credentials never leave the OS hardware layer.',
              ),
              const _PolicyParagraph(
                title: '4. SOVEREIGNTY & DELETION',
                body:
                    'You own your data completely. You can export a plaintext JSON vault backup verified with a SHA-256 integrity checksum at any time or permanently wipe all records via "Clear All Data".',
              ),
              const _PolicyParagraph(
                title: '5. PERMISSIONS TRANSPARENCY',
                body:
                    '• Notifications / Exact Alarms: Required strictly to trigger scheduled dose & hydration reminders on time.\n• Biometrics: Used strictly to authenticate vault access.\n• Vibration: Provides tactile haptic feedback upon logging doses.',
              ),
              const _PolicyParagraph(
                title: '6. PUBLIC POLICY URL (CLOUDFLARE PAGES)',
                body:
                    'Hosted for store compliance and public auditability at:\nhttps://privacy-jal-aushadhi.pages.dev',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(
                const ClipboardData(
                  text:
                      'Jal-Aushadhi Privacy Policy: 100% Offline, Zero Telemetry, Pure Local SQLite Storage. No data is ever collected or transmitted. Public URL: https://privacy-jal-aushadhi.pages.dev',
                ),
              );
              if (ctx.mounted) {
                AppFeedback.showToast(ctx, 'privacy summary & cloudflare url copied!');
              }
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
}

/// Shows the clinical and regulatory medical disclaimer dialog.
void showMedicalDisclaimerDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.alertRedMuted,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.alertRed.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.medical_services_outlined, size: 20, color: colors.alertRed),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'medical disclaimer',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.alertRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.alertRed.withValues(alpha: 0.3)),
                ),
                child: Text(
                  'NOT MEDICAL ADVICE: Jal-Aushadhi is an offline adherence companion and personal logging tool. It does not provide medical diagnoses, treatment, or clinical prescriptions.',
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    color: colors.alertRed,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const _PolicyParagraph(
                title: '1. CONSULT YOUR PHYSICIAN',
                body:
                    'Never adjust your medication dosage, schedule, or prescription regimen without consulting a licensed physician or pharmacist. Always adhere to your doctor’s prescribed instructions.',
              ),
              const _PolicyParagraph(
                title: '2. MEDICAL EMERGENCIES',
                body:
                    'Do NOT use this app in medical emergencies. If you suspect an adverse reaction, drug toxicity, or life-threatening situation, call your local emergency service (112 / 911 / 999) or visit the nearest emergency room immediately.',
              ),
              const _PolicyParagraph(
                title: '3. RELIABILITY & USER RESPONSIBILITY',
                body:
                    'You are responsible for entering accurate dosage and timing data. While alarms utilize high-priority exact alarm scheduling, device OEM battery managers or dead batteries can delay alarms. Do not rely solely on this app for life-critical medications.',
              ),
              const _PolicyParagraph(
                title: '4. LIMITATION OF LIABILITY',
                body:
                    'Under no circumstances shall the developers be liable for any missed doses, medication errors, adverse health events, or damages arising from the use of this software.',
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'i understand',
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
}

/// Shows developer contact info and one-tap anonymous system diagnostics clipboard export.
void showDeveloperContactDialog(
  BuildContext context, {
  required SettingsViewModel viewModel,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final colors = AppColors.of(ctx);
      return AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.border, width: 1.2),
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.slateBlueMuted.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.slateBlue.withValues(alpha: 0.3)),
              ),
              child: Icon(Icons.support_agent_outlined, size: 20, color: colors.slateBlueLight),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'contact & support',
                style: AppTypography.headlineSmall.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'developer details:',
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
                      'Jal-Aushadhi Core Engineering Team',
                      style: AppTypography.mono(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'contact: adityaa.developer@gmail.com',
                      style: AppTypography.mono(fontSize: 12.5, color: colors.slateBlueLight),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'github: github.com/adityaa-codes/jal-aushadhi',
                      style: AppTypography.mono(fontSize: 12.5, color: colors.textSecondary),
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
                onTap: () async {
                  final stats = await viewModel.getStorageStats();
                  final report = '''
### Jal-Aushadhi Diagnostics Report
- App Version: 1.0.0 (build 1)
- Environment: 100% Offline Local SQLite
- Platform OS: ${RuntimePlatform.operatingSystemLabel}
- Total Records: ${stats['totalRecords']}
- Medicines Count: ${stats['medsCount']}
- Water Logs Count: ${stats['waterCount']}
- Dose Logs Count: ${stats['dosesCount']}
- Estimated Storage: ${stats['estimatedKb']} KB
- Theme Mode: ${viewModel.settings.themeMode}
- Biometric Lock: ${viewModel.settings.biometricLockEnabled ? 'Active' : 'Disabled'}
- Auto-Reschedule On Boot: ${viewModel.settings.autoRescheduleOnBoot ? 'Active' : 'Disabled'}
- Timestamp: ${DateTime.now().toIso8601String()}
''';
                  await Clipboard.setData(ClipboardData(text: report));
                  if (ctx.mounted) {
                    AppFeedback.showToast(ctx, 'diagnostic report copied to clipboard!');
                  }
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.slateBlue),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.copy, size: 16, color: colors.slateBlueLight),
                      const SizedBox(width: 8),
                      Text(
                        'copy diagnostic report',
                        style: AppTypography.mono(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.slateBlueLight,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.slateBlue,
              foregroundColor: colors.onPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
}

class _PolicyParagraph extends StatelessWidget {
  final String title;
  final String body;

  const _PolicyParagraph({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.mono(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 12.5,
              height: 1.45,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
