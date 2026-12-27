import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

/// Soft tinted rounded icon badge with instant icon and color updates.
class IconTileBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final Color? backgroundColor;
  final double size;
  final double iconSize;

  const IconTileBadge({
    super.key,
    required this.icon,
    this.color,
    this.backgroundColor,
    this.size = 32,
    this.iconSize = 17,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fg = color ?? colors.slateBlue;
    final bg = backgroundColor ?? fg.withValues(alpha: 0.14);

    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: iconSize,
          color: fg,
        ),
      ),
    );
  }
}
