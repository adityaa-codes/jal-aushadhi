import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import 'vibration_scope.dart';

/// Optional haptic response emitted when a [FocusableSurface] is triggered.
enum SurfaceHaptic { none, tap, selection, success }

/// Accessible interactive container enforcing 48dp hit targets, a 2px focus ring,
/// instant press feedback (clipped highlight on decorated surfaces, native ink
/// ripple on plain rows/tabs), and press-down haptics without rubbery scaling.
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
    this.enableScaleFeedback = false,
    this.scaleFactor = 1.0,
    this.haptic = SurfaceHaptic.none,
  });

  @override
  State<FocusableSurface> createState() => _FocusableSurfaceState();
}

class _FocusableSurfaceState extends State<FocusableSurface> {
  bool _isFocused = false;
  bool _isPressed = false;
  bool _hapticFiredForPress = false;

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

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap == null) return;
    if (widget.haptic != SurfaceHaptic.none && widget.onLongPress == null) {
      _hapticFiredForPress = true;
      _emitHaptic(widget.haptic);
    }
    if (!_isPressed) {
      setState(() => _isPressed = true);
    }
  }

  void _handleTapUp(TapUpDetails _) {
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _handleTapCancel() {
    _hapticFiredForPress = false;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _handleTap() {
    if (widget.onTap == null) return;
    if (!_hapticFiredForPress) {
      _emitHaptic(widget.haptic);
    }
    _hapticFiredForPress = false;
    widget.onTap!();
  }

  void _handleLongPress() {
    if (widget.onLongPress == null) return;
    _hapticFiredForPress = false;
    _emitHaptic(SurfaceHaptic.selection);
    widget.onLongPress!();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final hasDecoration = widget.decoration != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pressOverlay = colors.textPrimary.withValues(
      alpha: _isPressed ? (isDark ? 0.10 : 0.08) : 0.0,
    );

    Widget visual = Padding(
      padding: widget.padding ?? EdgeInsets.zero,
      child: widget.alignment != null
          ? Align(alignment: widget.alignment!, child: widget.child)
          : widget.child,
    );

    if (hasDecoration) {
      visual = AnimatedContainer(
        duration: AppMotion.durationOf(context, AppMotion.fast),
        curve: AppMotion.curve,
        decoration: widget.decoration,
        clipBehavior: Clip.antiAlias,
        foregroundDecoration: enabled && _isPressed
            ? BoxDecoration(
                color: pressOverlay,
                borderRadius: widget.borderRadius,
              )
            : null,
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

    // Keep the native 48x48 hit target invisible around compact visual pills so
    // chips and buttons stay sleek without sacrificing touch accessibility.
    final hitTarget = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: widget.minWidth,
        minHeight: widget.minHeight,
      ),
      child: widget.shrinkWrap
          ? Center(widthFactor: 1, heightFactor: 1, child: visual)
          : Center(
              heightFactor: 1,
              child: SizedBox(width: double.infinity, child: visual),
            ),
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
          onTapDown: widget.onTap == null ? null : _handleTapDown,
          onTapUp: widget.onTap == null ? null : _handleTapUp,
          onTapCancel: widget.onTap == null ? null : _handleTapCancel,
          onTap: widget.onTap == null ? null : _handleTap,
          onLongPress: widget.onLongPress == null ? null : _handleLongPress,
          borderRadius: widget.borderRadius,
          splashColor: hasDecoration
              ? Colors.transparent
              : colors.textPrimary.withValues(alpha: isDark ? 0.10 : 0.08),
          highlightColor: hasDecoration
              ? Colors.transparent
              : colors.textPrimary.withValues(alpha: isDark ? 0.07 : 0.05),
          focusColor: colors.borderFocused.withValues(alpha: 0.25),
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
