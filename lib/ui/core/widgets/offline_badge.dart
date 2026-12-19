import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Offline status pill badge adapting cleanly across light and dark themes.
class OfflineBadge extends StatelessWidget {
  final String text;
  final Color? dotColor;

  const OfflineBadge({
    super.key,
    this.text = 'offline · local storage',
    this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final activeDot = dotColor ?? colors.sage;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: activeDot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text.toLowerCase(),
              style: AppTypography.microBadge.copyWith(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
