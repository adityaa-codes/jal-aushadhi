import 'package:material_ui/material_ui.dart';
import '../../../../../core/constants/app_metadata.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';
import '../../../../core/widgets/offline_badge.dart';
import 'settings_section_card.dart';

/// Legal notices, open-source licenses, diagnostics support, and onboarding replay section.
class SettingsAboutSection extends StatelessWidget {
  final VoidCallback onShowLicenses;
  final VoidCallback onShowPrivacyPolicy;
  final VoidCallback onShowMedicalDisclaimer;
  final VoidCallback onShowDeveloperContact;
  final VoidCallback onReplayOnboarding;

  const SettingsAboutSection({
    super.key,
    required this.onShowLicenses,
    required this.onShowPrivacyPolicy,
    required this.onShowMedicalDisclaimer,
    required this.onShowDeveloperContact,
    required this.onReplayOnboarding,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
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
              runSpacing: 6,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'about & legal compliance',
                    style: AppTypography.headlineSmall.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                OfflineBadge(
                  text: AppMetadata.versionLabel,
                  dotColor: colors.slateBlue,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'privacy-first · zero telemetry · open-source attribution',
            style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
          ),
          const SizedBox(height: 14),
          _LegalTile(
            icon: Icons.code,
            title: 'open source licenses & tool credits',
            subtitle: 'tribute to flutter, sqlite, local_auth, pdf, and community tools',
            onTap: onShowLicenses,
          ),
          const SizedBox(height: 8),
          _LegalTile(
            icon: Icons.shield_outlined,
            title: 'privacy policy (offline vault declaration)',
            subtitle: '100% on-device guarantee, zero tracking & store compliance',
            onTap: onShowPrivacyPolicy,
          ),
          const SizedBox(height: 8),
          _LegalTile(
            icon: Icons.medical_services_outlined,
            title: 'medical & regulatory disclaimer',
            subtitle: 'non-diagnostic tool, emergency protocols, and liability scope',
            onTap: onShowMedicalDisclaimer,
          ),
          const SizedBox(height: 8),
          _LegalTile(
            icon: Icons.support_agent_outlined,
            title: 'contact developer & bug report',
            subtitle: 'source repository, feedback, and one-tap diagnostics copy',
            onTap: onShowDeveloperContact,
          ),
          const SizedBox(height: 8),
          _LegalTile(
            icon: Icons.replay_outlined,
            title: 'replay onboarding walkthrough',
            subtitle: 'review clinical setup, biometrics, routine & medicine guides',
            onTap: onReplayOnboarding,
          ),
        ],
      ),
    );
  }
}

class _LegalTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _LegalTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return FocusableSurface(
      semanticLabel: '$title. $subtitle',
      shrinkWrap: false,
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.border),
            ),
            child: Icon(icon, size: 18, color: colors.slateBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 18, color: colors.textTertiary),
        ],
      ),
    );
  }
}
