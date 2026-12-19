import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Step 0: Privacy architecture pledge and offline storage disclosure.
class OnboardingStepPrivacy extends StatelessWidget {
  const OnboardingStepPrivacy({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: colors.slateBlueMuted.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colors.slateBlue.withValues(alpha: 0.4)),
          ),
          child: Text(
            'zero cloud telemetry · local sandbox',
            style: AppTypography.mono(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colors.slateBlue,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          header: true,
          child: Text(
            'jal aushadhi · clinical vault',
            style: AppTypography.headlineMedium.copyWith(
              letterSpacing: -0.5,
              color: colors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'sovereign personal health architecture designed for precision hydration cadence and meal-correlated prescription timing.',
          style: AppTypography.bodySmall.copyWith(
            height: 1.45,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 18),
        _PillarCard(
          icon: Icons.lock_outline,
          accentColor: colors.slateBlue,
          title: '100% on-device sqlite storage',
          badgeText: 'offline sandbox',
          description:
              'all medical records, pill stocks, timestamps, and fluid logs are stored strictly inside your local device sqlite database without OS-level database encryption enabled by the app. Zero remote telemetry and zero third-party cloud synchronization.',
        ),
        const SizedBox(height: 12),
        _PillarCard(
          icon: Icons.shield_outlined,
          accentColor: colors.sage,
          title: 'zero telemetry & analytics',
          badgeText: 'privacy pledge',
          description:
              'no tracking sdks, no advertising identifiers, no crash telemetry reporting, and no behavioral surveillance. Complete patient data autonomy.',
        ),
        const SizedBox(height: 12),
        _PillarCard(
          icon: Icons.sync_alt,
          accentColor: colors.alertAmber,
          title: 'dual health rhythm',
          badgeText: 'circadian homeostasis',
          description:
              'intelligent coordination between hydration intervals and meal-timed medication regimens that safeguards gastric digestive enzymes and avoids pill dysphagia.',
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_outlined, size: 18, color: colors.sage),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'this wizard will calibrate your metabolic fluid baseline, circadian schedule, and optional starter medications.',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _PillarCard extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String badgeText;
  final String description;

  const _PillarCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.badgeText,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toLowerCase(),
                      style: AppTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      badgeText.toLowerCase(),
                      style: AppTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: accentColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: AppTypography.sans(
              fontSize: 12.5,
              color: colors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
