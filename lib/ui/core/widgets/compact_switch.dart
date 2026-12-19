import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

/// Accessible toggle switch with a guaranteed 48x48 touch target and semantic label support.
class CompactSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeThumbColor;
  final Color? activeTrackColor;
  final Color? inactiveThumbColor;
  final Color? inactiveTrackColor;
  final String? semanticLabel;

  const CompactSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeThumbColor,
    this.activeTrackColor,
    this.inactiveThumbColor,
    this.inactiveTrackColor,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Switch(
              value: value,
              activeThumbColor: activeThumbColor ?? colors.slateBlue,
              activeTrackColor: activeTrackColor ?? colors.slateBlueMuted,
              inactiveThumbColor: inactiveThumbColor ?? colors.textTertiary,
              inactiveTrackColor: inactiveTrackColor ?? colors.surfaceElevated,
              trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
                (states) => states.contains(WidgetState.focused)
                    ? colors.borderFocused
                    : colors.border,
              ),
              trackOutlineWidth: WidgetStateProperty.resolveWith<double>(
                (states) => states.contains(WidgetState.focused) ? 2.0 : 1.2,
              ),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );
  }
}
