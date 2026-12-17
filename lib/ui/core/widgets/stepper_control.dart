import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'tactile_pressable.dart';

class StepperControl extends StatelessWidget {
  final String valueText;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final Color? accentColor;

  const StepperControl({
    super.key,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildButton(
            text: '−',
            onTap: onDecrement,
            semanticLabel: 'Decrease dose',
          ),
          Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) {
                return ScaleTransition(
                  scale: Tween<double>(begin: 0.90, end: 1.0).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child: Text(
                valueText.toLowerCase(),
                key: ValueKey<String>(valueText),
                style: AppTypography.mono(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: accentColor ?? AppColors.textPrimary,
                ),
              ),
            ),
          ),
          _buildButton(
            text: '+',
            onTap: onIncrement,
            semanticLabel: 'Increase dose',
          ),
        ],
      ),
    );
  }

  Widget _buildButton({
    required String text,
    required VoidCallback onTap,
    required String semanticLabel,
  }) {
    return Semantics(
      label: semanticLabel,
      button: true,
      child: TactilePressable(
        onTap: onTap,
        scaleFactor: 0.92,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          child: Text(
            text,
            style: AppTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
