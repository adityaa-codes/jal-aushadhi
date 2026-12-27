import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';

/// Compact tonal choice chip (28-32px visual height) wrapped in a 48dp native touch target.
class CompactChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;
  final Color? selectedColor;
  final IconData? icon;
  final String? semanticLabel;

  const CompactChip({
    super.key,
    required this.label,
    required this.isSelected,
    this.onTap,
    this.selectedColor,
    this.icon,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final activeColor = selectedColor ?? colors.sage;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);

    final selectedBg = Color.alphaBlend(
      activeColor.withValues(alpha: 0.14),
      colors.surface,
    );

    return FocusableSurface(
      onTap: onTap,
      semanticLabel: semanticLabel ?? label,
      semanticSelected: isSelected,
      haptic: SurfaceHaptic.selection,
      borderRadius: BorderRadius.circular(999),
      decoration: BoxDecoration(
        color: isSelected ? selectedBg : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isSelected
              ? activeColor.withValues(alpha: 0.55)
              : colors.textPrimary.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 28),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: isSelected ? activeColor : colors.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  label.toLowerCase(),
                  overflow: TextOverflow.ellipsis,
                  maxLines: textScale > 1.35 ? 2 : 1,
                  style: AppTypography.sans(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? activeColor : colors.textSecondary,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
