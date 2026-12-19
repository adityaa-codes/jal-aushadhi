import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/focusable_surface.dart';

/// Displays clinical locker capabilities showcase inside Onboarding Step 4.
class OnboardingMedicineShowcaseCard extends StatelessWidget {
  const OnboardingMedicineShowcaseCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'locker capabilities showcase',
              style: AppTypography.labelMono.copyWith(color: colors.textTertiary),
            ),
          ),
          const SizedBox(height: 12),
          _ShowcaseTile(
            icon: Icons.restaurant_outlined,
            accentColor: colors.sage,
            title: '1. meal-correlated timing',
            description:
                'intelligently synchronizes medication alerts before food (fasting), with meal, or post-meal according to your circadian schedule.',
          ),
          const SizedBox(height: 10),
          _ShowcaseTile(
            icon: Icons.warning_amber_rounded,
            accentColor: colors.alertRed,
            title: '2. critical alarm bypass',
            description:
                'life-essential medications ring high-priority wake-locks even during silent mode and deep Android Doze mode.',
          ),
          const SizedBox(height: 10),
          _ShowcaseTile(
            icon: Icons.inventory_2_outlined,
            accentColor: colors.slateBlue,
            title: '3. auto inventory & refill warnings',
            description:
                'automatically decrements pill stocks upon dose verification and sounds warnings when N units remain.',
          ),
        ],
      ),
    );
  }
}

class _ShowcaseTile extends StatelessWidget {
  final IconData icon;
  final Color accentColor;
  final String title;
  final String description;

  const _ShowcaseTile({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(icon, size: 15, color: accentColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toLowerCase(),
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: AppTypography.sans(
                  fontSize: 11.5,
                  color: colors.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Selectable 1-tap preset prescription card inside Onboarding Step 4.
class OnboardingMedicinePresetCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String tag;
  final Color tagColor;
  final bool isSelected;
  final VoidCallback onTap;

  const OnboardingMedicinePresetCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.tagColor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final Color tagMutedBg = tagColor == colors.alertRed
        ? colors.alertRedMuted
        : (tagColor == colors.alertAmber ? colors.alertAmberMuted : colors.sageMuted);
    return FocusableSurface(
      semanticLabel: '$title, $tag, $subtitle',
      semanticSelected: isSelected,
      shrinkWrap: false,
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected ? colors.surfaceElevated : colors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isSelected ? tagColor : colors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isSelected ? Icons.check_circle : Icons.radio_button_off,
            size: 18,
            color: isSelected ? tagColor : colors.textTertiary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title.toLowerCase(),
                      style: AppTypography.mono(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: tagMutedBg,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        tag.toLowerCase(),
                        style: AppTypography.mono(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: tagColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle.toLowerCase(),
                  style: AppTypography.sans(
                    fontSize: 11.5,
                    color: colors.textSecondary,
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
