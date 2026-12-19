import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'tactile_pressable.dart';

/// Accessible +/- numeric stepper enforcing 48dp hit targets and domain-specific labels.
class StepperControl extends StatelessWidget {
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final Color? accentColor;
  final String itemLabel;

  const StepperControl({
    super.key,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
    this.accentColor,
    this.itemLabel = 'value',
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final animDuration = disableAnimations ? Duration.zero : const Duration(milliseconds: 180);

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildButton(
            context,
            text: '−',
            onTap: onDecrement,
            semanticLabel: 'Decrease $itemLabel',
          ),
          Flexible(
            child: Semantics(
              label: '$itemLabel: ${valueText.toLowerCase()}',
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AnimatedSwitcher(
                    duration: animDuration,
                    transitionBuilder: (child, animation) {
                      if (disableAnimations) return child;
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
                        color: accentColor ?? colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          _buildButton(
            context,
            text: '+',
            onTap: onIncrement,
            semanticLabel: 'Increase $itemLabel',
          ),
        ],
      ),
    );
  }

  Widget _buildButton(
    BuildContext context, {
    required String text,
    required VoidCallback? onTap,
    required String semanticLabel,
  }) {
    final colors = AppColors.of(context);
    final isEnabled = onTap != null;
    final content = Container(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      alignment: Alignment.center,
      child: Text(
        text,
        style: AppTypography.mono(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: isEnabled
              ? colors.textSecondary
              : colors.textTertiary.withValues(alpha: 0.4),
        ),
      ),
    );
    if (!isEnabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: semanticLabel,
        excludeSemantics: true,
        child: content,
      );
    }
    return TactilePressable(
      onTap: onTap,
      scaleFactor: 0.92,
      semanticLabel: semanticLabel,
      child: content,
    );
  }
}
