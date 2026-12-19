import 'package:material_ui/material_ui.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/compact_chip.dart';

/// Displays a single summary metric column inside [ActivityFilterPanel].
class ActivityStatCell extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;

  const ActivityStatCell({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      label: '${label.toLowerCase()}: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 12, color: accentColor),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label.toLowerCase(),
            style: AppTypography.mono(fontSize: 10.5, color: colors.textTertiary),
            textAlign: TextAlign.center,
            maxLines: MediaQuery.textScalerOf(context).scale(1.0) > 1.35 ? 2 : 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Renders a labeled horizontal row of filter chips that stacks cleanly under large text scaling.
class ActivityFilterRow extends StatelessWidget {
  final String label;
  final Widget chips;

  const ActivityFilterRow({
    super.key,
    required this.label,
    required this.chips,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isLargeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.35;
    final labelText = Text(
      label,
      style: AppTypography.mono(fontSize: 11, color: colors.textTertiary),
    );
    final scroller = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: chips,
    );
    if (isLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [labelText, const SizedBox(height: 4), scroller],
      );
    }
    return Row(
      children: [
        SizedBox(width: 50, child: labelText),
        Expanded(child: scroller),
      ],
    );
  }
}

/// Filter chip with concise tooltip wrapper for [ActivityFilterPanel].
class ActivityFilterChipItem extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color? selectedColor;
  final IconData? icon;

  const ActivityFilterChipItem({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.selectedColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Filter: $label',
      excludeFromSemantics: true,
      child: CompactChip(
        label: label,
        isSelected: isSelected,
        onTap: onTap,
        selectedColor: selectedColor,
        icon: icon,
      ),
    );
  }
}
