import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_typography.dart';

/// Custom-painted glass water vessel interpolating liquid level smoothly with
/// subtle static ticks, glass sheen, and calm resting bubbles (no wave gimmick).
class WaterVesselGauge extends StatelessWidget {
  final double progress;
  final double width;
  final double height;
  final bool showTicks;
  final bool showBubbles;
  final String? centerLabel;
  final Widget? child;

  const WaterVesselGauge({
    super.key,
    required this.progress,
    this.width = 48,
    this.height = 56,
    this.showTicks = false,
    this.showBubbles = true,
    this.centerLabel,
    this.child,
  });

  /// Compact vessel tuned for the `today` water summary row with the percentage inside the liquid.
  const WaterVesselGauge.mini({
    super.key,
    required this.progress,
    required this.centerLabel,
  })  : width = 46,
        height = 54,
        showTicks = false,
        showBubbles = true,
        child = null;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final liquidColor = colors.slateBlue;
    final liquidTopColor = isDark
        ? Color.lerp(liquidColor, Colors.white, 0.22)!
        : Color.lerp(liquidColor, Colors.white, 0.26)!;
    final duration = AppMotion.durationOf(context, AppMotion.fill);

    return SizedBox(
      width: widgetWidth(width),
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: clamped, end: clamped),
        duration: duration,
        curve: AppMotion.curve,
        builder: (context, animatedProgress, _) {
          final labelInLiquid = animatedProgress >= 0.36;
          return Stack(
            children: [
              CustomPaint(
                size: Size(width, height),
                painter: _WaterVesselPainter(
                  progress: animatedProgress,
                  liquidColor: liquidColor,
                  liquidTopColor: liquidTopColor,
                  glassBorder:
                      colors.slateBlue.withValues(alpha: isDark ? 0.35 : 0.42),
                  glassFill: colors.surfaceElevated
                      .withValues(alpha: isDark ? 0.72 : 0.85),
                  tickColor: colors.textTertiary.withValues(alpha: 0.42),
                  showTicks: showTicks,
                  showBubbles: showBubbles,
                ),
              ),
              if (child != null)
                Positioned.fill(child: child!)
              else if (centerLabel != null)
                Positioned(
                  left: 2,
                  right: 2,
                  bottom: labelInLiquid
                      ? (height * animatedProgress * 0.22)
                          .clamp(6.0, height * 0.36)
                      : null,
                  top: labelInLiquid ? null : 8,
                  child: Text(
                    centerLabel!.toLowerCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: AppTypography.mono(
                      fontSize: width < 60 ? 10.5 : 13,
                      fontWeight: FontWeight.w700,
                      color: labelInLiquid ? colors.onPrimary : colors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static double widgetWidth(double w) => w;
}

class _WaterVesselPainter extends CustomPainter {
  final double progress;
  final Color liquidColor;
  final Color liquidTopColor;
  final Color glassBorder;
  final Color glassFill;
  final Color tickColor;
  final bool showTicks;
  final bool showBubbles;

  const _WaterVesselPainter({
    required this.progress,
    required this.liquidColor,
    required this.liquidTopColor,
    required this.glassBorder,
    required this.glassFill,
    required this.tickColor,
    required this.showTicks,
    required this.showBubbles,
  });

  Path _vesselPath(Size size) {
    final w = size.width;
    final h = size.height;
    final topInset = w * 0.04;
    final bottomInset = w * 0.14;
    final r = math.min(w, h) * 0.2;
    return Path()
      ..moveTo(topInset, r * 0.28)
      ..lineTo(w - topInset, r * 0.28)
      ..lineTo(w - bottomInset, h - r)
      ..quadraticBezierTo(w - bottomInset, h - 1.5, w - bottomInset - r * 0.9, h - 1.5)
      ..lineTo(bottomInset + r * 0.9, h - 1.5)
      ..quadraticBezierTo(bottomInset, h - 1.5, bottomInset, h - r)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _vesselPath(size);
    canvas.drawPath(path, Paint()..color = glassFill);

    if (progress > 0) {
      canvas.save();
      canvas.clipPath(path);

      final fillHeight = size.height * progress;
      final baseY = size.height - fillHeight;
      final liquidRect = Rect.fromLTWH(0, baseY, size.width, fillHeight);

      final grad = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          liquidTopColor.withValues(alpha: 0.92),
          liquidColor,
        ],
      );
      canvas.drawRect(
        liquidRect,
        Paint()..shader = grad.createShader(Offset.zero & size),
      );

      final glossPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..strokeWidth = size.width < 64 ? 1.5 : 3.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(size.width * 0.18, size.height * 0.14),
        Offset(size.width * 0.23, size.height * 0.78),
        glossPaint,
      );

      if (showBubbles && progress > 0.22) {
        final bubblePaint = Paint()..color = Colors.white.withValues(alpha: 0.24);
        final rScale = size.width < 64 ? 1.0 : 1.7;
        canvas.drawCircle(
          Offset(size.width * 0.34, size.height - fillHeight * 0.35),
          1.4 * rScale,
          bubblePaint,
        );
        canvas.drawCircle(
          Offset(size.width * 0.64, size.height - fillHeight * 0.56),
          1.9 * rScale,
          bubblePaint,
        );
        if (size.width >= 64) {
          canvas.drawCircle(
            Offset(size.width * 0.5, size.height - fillHeight * 0.24),
            1.6 * rScale,
            bubblePaint,
          );
        }
      }
      canvas.restore();
    }

    if (showTicks) {
      final tickPaint = Paint()
        ..color = tickColor
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round;
      final topInset = size.width * 0.04;
      final bottomInset = size.width * 0.14;
      for (final frac in const [0.25, 0.5, 0.75]) {
        final y = size.height * (1 - frac);
        final wallInset = topInset + (bottomInset - topInset) * (1 - frac);
        final rightEdge = size.width - wallInset - 6;
        canvas.drawLine(Offset(rightEdge - 8, y), Offset(rightEdge, y), tickPaint);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = glassBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _WaterVesselPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.liquidColor != liquidColor ||
      oldDelegate.glassBorder != glassBorder ||
      oldDelegate.showTicks != showTicks ||
      oldDelegate.showBubbles != showBubbles;
}
