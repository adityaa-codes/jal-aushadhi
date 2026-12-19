import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/tactile_pressable.dart';

/// Selectable time anchor card for wake, sleep, and meal slots in Onboarding Step 2.
class OnboardingRoutineTimeCard extends StatelessWidget {
  final String title;
  final String time;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const OnboardingRoutineTimeCard({
    super.key,
    required this.title,
    required this.time,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final formattedTitle = title.toLowerCase().endsWith('time')
        ? title.toLowerCase()
        : '${title.toLowerCase()} time';
    return TactilePressable(
      semanticLabel: '$formattedTitle: $time. Tap to edit',
      onTap: onTap,
      scaleFactor: 0.96,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: accentColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title.toLowerCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.mono(
                      fontSize: 11,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              time,
              style: AppTypography.mono(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Alert banner surfacing circadian ordering overlaps between wake, meals, and sleep.
class OnboardingCircadianWarningBanner extends StatelessWidget {
  final List<String> issues;

  const OnboardingCircadianWarningBanner({
    super.key,
    required this.issues,
  });

  @override
  Widget build(BuildContext context) {
    if (issues.isEmpty) return const SizedBox.shrink();
    final colors = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.alertAmberMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.alertAmber.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: colors.alertAmber,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'routine timing notice',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.alertAmber,
                  ),
                ),
                const SizedBox(height: 3),
                ...issues.map(
                  (msg) => Text(
                    '• $msg',
                    style: AppTypography.sans(
                      fontSize: 11.5,
                      color: colors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Educational card explaining gastric enzyme dilution pauses.
class OnboardingRoutineRationaleCard extends StatelessWidget {
  const OnboardingRoutineRationaleCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.biotech_outlined, size: 20, color: colors.sage),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'clinical rationale · gastric enzyme dilution',
                  style: AppTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.sage,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'drinking significant fluid volumes immediately before or after meals dilutes hydrochloric acid (HCl) and pepsin enzymes in gastric juice, impairing digestive kinetics. Jal-Aushadhi silences water reminders during these digestion buffer windows.',
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
