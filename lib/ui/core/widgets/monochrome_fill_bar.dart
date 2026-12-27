import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Monochrome linear progress bar respecting reduced motion and WCAG border contrast.
class MonochromeFillBar extends StatelessWidget {
  final double progress;
  final Color? fillColor;
  final double height;
  final Color? trackColor;
  final String? semanticLabel;

  const MonochromeFillBar({
    super.key,
    required this.progress,
    this.fillColor,
    this.height = 10,
    this.trackColor,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final activeFill = fillColor ?? colors.slateBlue;

    Widget bar = Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: trackColor ?? colors.surfaceElevated,
        borderRadius: BorderRadius.circular(height),
        border: Border.all(
          color: colors.textPrimary.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: clamped),
        duration: AppMotion.durationOf(context, AppMotion.barFill),
        curve: AppMotion.curve,
        builder: (context, animatedVal, _) {
          return FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: animatedVal.clamp(0.0, 1.0),
            child: AnimatedContainer(
              duration: AppMotion.durationOf(context, AppMotion.medium),
              curve: AppMotion.curve,
              decoration: BoxDecoration(
                color: activeFill,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          );
        },
      ),
    );

    if (semanticLabel != null) {
      bar = Semantics(
        label: semanticLabel,
        value: '${(clamped * 100).round()}%',
        child: bar,
      );
    }
    return bar;
  }
}
