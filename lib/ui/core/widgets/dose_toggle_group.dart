import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'tactile_pressable.dart';

class DoseToggleGroup extends StatelessWidget {
  final String? currentAction;
  final ValueChanged<String> onToggle;

  const DoseToggleGroup({
    super.key,
    required this.currentAction,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final active = currentAction?.toLowerCase();

    return Row(
      children: [
        // 1. Taken Toggle
        _buildSegment(
          label: 'taken',
          icon: active == 'taken' ? Icons.check : null,
          isSelected: active == 'taken',
          activeBg: AppColors.sage,
          activeFg: AppColors.onPrimary,
          inactiveBg: AppColors.surfaceElevated,
          inactiveBorder: AppColors.border,
          inactiveFg: AppColors.textPrimary,
          flex: 4,
          onTap: () => _handleTap('taken'),
        ),
        const SizedBox(width: 6),

        // 2. Snooze Toggle
        _buildSegment(
          label: 'snooze',
          icon: active == 'snooze' ? Icons.snooze : null,
          isSelected: active == 'snooze',
          activeBg: AppColors.alertAmber,
          activeFg: AppColors.background,
          inactiveBg: AppColors.surfaceElevated,
          inactiveBorder: AppColors.border,
          inactiveFg: AppColors.textSecondary,
          flex: 3,
          onTap: () => _handleTap('snooze'),
        ),
        const SizedBox(width: 6),

        // 3. Skip Toggle
        _buildSegment(
          label: 'skip',
          icon: active == 'skip' ? Icons.close : null,
          isSelected: active == 'skip',
          activeBg: AppColors.borderFocused,
          activeFg: AppColors.onPrimary,
          inactiveBg: AppColors.surfaceElevated,
          inactiveBorder: AppColors.border,
          inactiveFg: AppColors.textSecondary,
          flex: 3,
          onTap: () => _handleTap('skip'),
        ),
      ],
    );
  }

  void _handleTap(String action) {
    HapticFeedback.lightImpact();
    onToggle(action);
  }

  Widget _buildSegment({
    required String label,
    required IconData? icon,
    required bool isSelected,
    required Color activeBg,
    required Color activeFg,
    required Color inactiveBg,
    required Color inactiveBorder,
    required Color inactiveFg,
    required int flex,
    required VoidCallback onTap,
  }) {
    return Expanded(
      flex: flex,
      child: Semantics(
        selected: isSelected,
        button: true,
        label: label,
        child: TactilePressable(
          onTap: onTap,
          scaleFactor: 0.94,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected ? activeBg : inactiveBg,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isSelected ? activeBg : inactiveBorder,
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 11.5, color: activeFg),
                  const SizedBox(width: 3),
                ],
                Flexible(
                  child: Text(
                    label,
                    style: AppTypography.mono(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? activeFg : inactiveFg,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
