import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'vibration_scope.dart';

/// Optional haptic response emitted when a [FocusableSurface] is triggered.
enum SurfaceHaptic { none, tap, selection, success }

/// Accessible interactive container enforcing 48dp hit targets, a 2px focus ring,
/// subtle press compression, and smooth decoration transitions.
class FocusableSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool semanticButton;
  final bool? semanticSelected;
  final bool excludeSemantics;
  final BorderRadius borderRadius;
  final double minWidth;
  final double minHeight;
  final BoxDecoration? decoration;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry? alignment;
  final bool shrinkWrap;
  final bool enableScaleFeedback;
  final double scaleFactor;
  final SurfaceHaptic haptic;

  const FocusableSurface({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.semanticButton = true,
    this.semanticSelected,
    this.excludeSemantics = true,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
    this.minWidth = 48,
    this.minHeight = 48,
    this.decoration,
    this.padding,
    this.alignment,
    this.shrinkWrap = true,
    this.enableScaleFeedback = true,
    this.scaleFactor = 0.97,
    this.haptic = SurfaceHaptic.none,
  });

  @override
  State<FocusableSurface> createState() => _FocusableSurfaceState();
}

class _FocusableSurfaceState extends State<FocusableSurface> {
  bool _isFocused = false;
  bool _isPressed = false;

  void _emitHaptic(SurfaceHaptic kind) {
    final vib = VibrationScope.maybeOf(context);
    if (vib == null) return;
    switch (kind) {
      case SurfaceHaptic.none:
        break;
      case SurfaceHaptic.tap:
        vib.tap();
      case SurfaceHaptic.selection:
        vib.selection();
      case SurfaceHaptic.success:
        vib.success();
    }
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    _emitHaptic(widget.haptic);
    widget.onTap!();
  }

  void _handleLongPress() {
    if (widget.onLongPress == null) return;
    _emitHaptic(SurfaceHaptic.selection);
    widget.onLongPress!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final reduced = AppMotion.reduced(context);

    Widget visual = Padding(
      padding: widget.padding ?? EdgeInsets.zero,
      child: widget.alignment != null
          ? Align(alignment: widget.alignment!, child: widget.child)
          : widget.child,
    );

    if (widget.decoration != null) {
      visual = AnimatedContainer(
        duration: AppMotion.durationOf(context, AppMotion.fast),
        curve: AppMotion.curve,
        decoration: widget.decoration,
        clipBehavior: Clip.antiAlias,
        child: visual,
      );
    }

    if (_isFocused) {
      visual = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          border: Border.all(color: colors.borderFocused, width: 2.0),
        ),
        child: visual,
      );
    }

    if (widget.enableScaleFeedback && enabled && !reduced) {
      visual = AnimatedScale(
        scale: _isPressed ? widget.scaleFactor : 1.0,
        duration: _isPressed ? AppMotion.tap : AppMotion.tapRelease,
        curve: _isPressed ? Curves.easeOut : AppMotion.popCurve,
        child: visual,
      );
    }

    // Keep the native 48x48 hit target invisible around compact visual pills so
    // chips and buttons stay sleek without sacrificing touch accessibility.
    final hitTarget = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: widget.minWidth,
        minHeight: widget.minHeight,
      ),
      child: widget.shrinkWrap
          ? Center(widthFactor: 1, heightFactor: 1, child: visual)
          : SizedBox(width: double.infinity, child: visual),
    );

    return Semantics(
      button: widget.semanticButton,
      enabled: enabled,
      selected: widget.semanticSelected,
      label: widget.semanticLabel,
      excludeSemantics: widget.excludeSemantics && widget.semanticLabel != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap == null ? null : _handleTap,
          onLongPress: widget.onLongPress == null ? null : _handleLongPress,
          borderRadius: widget.borderRadius,
          splashColor: widget.decoration != null
              ? Colors.transparent
              : null,
          highlightColor: widget.decoration != null
              ? Colors.transparent
              : null,
          focusColor: colors.borderFocused.withValues(alpha: 0.25),
          onHighlightChanged: (highlighted) {
            if (_isPressed != highlighted) {
              setState(() => _isPressed = highlighted);
            }
          },
          onFocusChange: (focused) {
            if (_isFocused != focused) {
              setState(() => _isFocused = focused);
            }
          },
          child: hitTarget,
        ),
      ),
    );
  }
}

/// Builds an [OutlinedButton] style that restores a 2px high-contrast keyboard focus outline.
ButtonStyle outlinedFocusStyle({
  required AppColorTokens colors,
  required Color restBorderColor,
  double restBorderWidth = 1.0,
  Color? foregroundColor,
  Color? backgroundColor,
  EdgeInsetsGeometry? padding,
  double radius = 6.0,
  Size minimumSize = const Size(48, 48),
}) {
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll<Size>(minimumSize),
    tapTargetSize: MaterialTapTargetSize.padded,
    foregroundColor: foregroundColor == null
        ? null
        : WidgetStatePropertyAll<Color>(foregroundColor),
    backgroundColor: backgroundColor == null
        ? null
        : WidgetStatePropertyAll<Color>(backgroundColor),
    padding: padding == null
        ? null
        : WidgetStatePropertyAll<EdgeInsetsGeometry>(padding),
    shape: WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
    ),
    overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
      if (states.contains(WidgetState.focused) ||
          states.contains(WidgetState.hovered)) {
        return colors.borderFocused.withValues(alpha: 0.2);
      }
      return null;
    }),
    side: WidgetStateProperty.resolveWith<BorderSide>((states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: colors.borderFocused, width: 2.0);
      }
      return BorderSide(color: restBorderColor, width: restBorderWidth);
    }),
  );
}
