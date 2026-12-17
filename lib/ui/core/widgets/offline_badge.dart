import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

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
    final activeDot = dotColor ?? AppColors.sage;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.border, width: 1),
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
          Text(
            text.toLowerCase(),
            style: AppTypography.microBadge,
          ),
        ],
      ),
    );
  }
}
