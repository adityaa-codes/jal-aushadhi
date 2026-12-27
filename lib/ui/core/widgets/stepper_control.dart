import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'focusable_surface.dart';

/// Accessible +/- numeric stepper with circular ink feedback, press-down selection
/// ticks, 48dp hit targets, and instant tabular readout updates.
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

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildButton(
            context,
            icon: Icons.remove_rounded,
            onTap: onDecrement,
            semanticLabel: 'Decrease $itemLabel',
          ),
          Flexible(
            child: Semantics(
              label: '$itemLabel: ${valueText.toLowerCase()}',
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      valueText.toLowerCase(),
                      key: ValueKey<String>(valueText),
                      style: AppTypography.mono(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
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
            icon: Icons.add_rounded,
            onTap: onIncrement,
            semanticLabel: 'Increase $itemLabel',
            color: accentColor,
          ),
        ],
      ),
    );
  }

  Widget _buildButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback? onTap,
    required String semanticLabel,
    Color? color,
  }) {
    final colors = AppColors.of(context);
    final isEnabled = onTap != null;
    final iconWidget = Icon(
      icon,
      size: 18,
      color: isEnabled
          ? (color ?? colors.textSecondary)
          : colors.textTertiary.withValues(alpha: 0.4),
    );

    if (!isEnabled) {
      return Semantics(
        button: true,
        enabled: false,
        label: semanticLabel,
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          alignment: Alignment.center,
          child: iconWidget,
        ),
      );
    }

    return FocusableSurface(
      onTap: onTap,
      haptic: SurfaceHaptic.selection,
      semanticLabel: semanticLabel,
      borderRadius: BorderRadius.circular(999),
      alignment: Alignment.center,
      child: iconWidget,
    );
  }
}
