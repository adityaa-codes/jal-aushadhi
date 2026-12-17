import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class MonochromeFillBar extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final Color? fillColor;
  final double height;
  final Color? trackColor;

  const MonochromeFillBar({
    super.key,
    required this.progress,
    this.fillColor,
    this.height = 10,
    this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final activeFill = fillColor ?? AppColors.slateBlue;

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: trackColor ?? AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: clamped),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        builder: (context, animatedVal, _) {
          return FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: animatedVal.clamp(0.0, 1.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: activeFill,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          );
        },
      ),
    );
  }
}
