import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import 'icon_tile_badge.dart';

/// Maps a medicine format string (`pill`, `capsule`, `drops`, `syrup`) to a calm Material icon.
IconData iconForMedicineFormat(String format) {
  return switch (format.trim().toLowerCase()) {
    'capsule' => Icons.medication_rounded,
    'drops' => Icons.water_drop_rounded,
    'syrup' => Icons.local_drink_rounded,
    _ => Icons.circle_outlined,
  };
}

/// Tinted format badge used next to medicine names and format chips.
class MedicineFormatIcon extends StatelessWidget {
  final String format;
  final bool isUrgent;
  final bool isMuted;
  final double size;

  const MedicineFormatIcon({
    super.key,
    required this.format,
    this.isUrgent = false,
    this.isMuted = false,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final color = isUrgent
        ? colors.alertRed
        : (isMuted ? colors.textTertiary : _colorForFormat(format, colors));
    final bg = isUrgent
        ? colors.alertRedMuted
        : (isMuted ? colors.surfaceElevated : color.withValues(alpha: 0.14));

    final iconData = switch (format.trim().toLowerCase()) {
      'capsule' => Icons.medication_rounded,
      'drops' => Icons.water_drop_rounded,
      'syrup' => Icons.science_rounded,
      _ => Icons.medication_liquid_rounded,
    };
    return IconTileBadge(
      icon: format.trim().toLowerCase() == 'pill' ? Icons.adjust_rounded : iconData,
      color: color,
      backgroundColor: bg,
      size: size,
      iconSize: size * 0.54,
    );
  }

  static Color _colorForFormat(String format, AppColorTokens colors) {
    return switch (format.trim().toLowerCase()) {
      'drops' => colors.slateBlue,
      'syrup' => colors.alertAmber,
      _ => colors.sage,
    };
  }
}
