import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class CompactSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final Color? activeThumbColor;
  final Color? activeTrackColor;
  final Color? inactiveThumbColor;
  final Color? inactiveTrackColor;

  const CompactSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeThumbColor,
    this.activeTrackColor,
    this.inactiveThumbColor,
    this.inactiveTrackColor,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      enabled: true,
      child: SizedBox(
        height: 32,
        child: Transform.scale(
          scale: 0.78,
          child: Switch(
            value: value,
            activeThumbColor: activeThumbColor ?? AppColors.slateBlue,
            activeTrackColor: activeTrackColor ?? AppColors.slateBlueMuted,
            inactiveThumbColor: inactiveThumbColor ?? AppColors.textTertiary,
            inactiveTrackColor: inactiveTrackColor ?? AppColors.surfaceElevated,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }
}
