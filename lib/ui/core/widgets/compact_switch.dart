import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import 'vibration_scope.dart';

/// Sleek 42x24 visual toggle switch inside an invisible 48x48 accessible touch target.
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
    final activeTrack = activeTrackColor ?? colors.slateBlue;
    final activeThumb = activeThumbColor ?? colors.onPrimary;
    final inactiveTrack = inactiveTrackColor ?? colors.surfaceElevated;
    final inactiveThumb = inactiveThumbColor ?? colors.textSecondary;

    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Transform.scale(
              scale: 0.78,
              child: Switch(
                value: value,
                activeThumbColor: activeThumb,
                activeTrackColor: activeTrack,
                inactiveThumbColor: inactiveThumb,
                inactiveTrackColor: inactiveTrack,
                thumbColor: WidgetStateProperty.resolveWith<Color>(
                  (states) => states.contains(WidgetState.selected)
                      ? activeThumb
                      : inactiveThumb,
                ),
                trackColor: WidgetStateProperty.resolveWith<Color>(
                  (states) => states.contains(WidgetState.selected)
                      ? activeTrack
                      : inactiveTrack,
                ),
                trackOutlineColor: WidgetStateProperty.resolveWith<Color>(
                  (states) {
                    if (states.contains(WidgetState.focused)) {
                      return colors.borderFocused;
                    }
                    if (states.contains(WidgetState.selected)) {
                      return activeTrack;
                    }
                    return colors.textPrimary.withValues(alpha: 0.18);
                  },
                ),
                trackOutlineWidth: WidgetStateProperty.resolveWith<double>(
                  (states) => states.contains(WidgetState.focused) ? 2.0 : 1.1,
                ),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onChanged: (next) {
                  VibrationScope.maybeOf(context)?.selection();
                  onChanged(next);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
