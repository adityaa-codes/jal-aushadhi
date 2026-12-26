import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Soft tinted 32x32 icon badge with smooth color and icon transitions.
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
      child: AnimatedContainer(
        duration: AppMotion.durationOf(context, AppMotion.medium),
        curve: AppMotion.curve,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: AppMotion.durationOf(context, AppMotion.fast),
          switchInCurve: AppMotion.popCurve,
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: Tween<double>(begin: 0.72, end: 1.0).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: Icon(
            icon,
            key: ValueKey<int>(icon.codePoint),
            size: iconSize,
            color: fg,
          ),
        ),
      ),
    );
  }
}
