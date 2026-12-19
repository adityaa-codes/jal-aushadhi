import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';

/// Accessible compact choice chip maintaining WCAG contrast and minimum 48dp hit size.
class CompactChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final Color? selectedColor;
  final IconData? icon;

  const CompactChip({
    super.key,
    required this.label,
    required this.isSelected,
    this.onTap,
    this.selectedColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final activeColor = selectedColor ?? colors.sage;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 180);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final selectedBg = Color.alphaBlend(
      activeColor.withValues(alpha: 0.14),
      colors.surface,
    );

    return FocusableSurface(
      onTap: onTap,
      semanticLabel: label,
      semanticSelected: isSelected,
      borderRadius: BorderRadius.circular(5),
      decoration: BoxDecoration(
        color: isSelected ? selectedBg : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isSelected ? activeColor : colors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              AnimatedScale(
                scale: isSelected && !disableAnimations ? 1.05 : 1.0,
                duration: animDuration,
                curve: Curves.easeOutCubic,
                child: Icon(
                  icon,
                  size: 13,
                  color: isSelected ? activeColor : colors.textSecondary,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label.toLowerCase(),
                overflow: TextOverflow.ellipsis,
                maxLines: textScale > 1.35 ? 2 : 1,
                style: AppTypography.mono(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: isSelected ? activeColor : colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
