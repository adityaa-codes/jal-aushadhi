import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';

/// Accessible interactive container enforcing 48dp hit targets and a high-contrast 2px focus ring.
class FocusableSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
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

  const FocusableSurface({
    super.key,
    required this.child,
    required this.onTap,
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
  });

  @override
  State<FocusableSurface> createState() => _FocusableSurfaceState();
}

class _FocusableSurfaceState extends State<FocusableSurface> {
  bool _isFocused = false;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final enabled = widget.onTap != null;

    Widget surface = Ink(
      decoration: widget.decoration,
      child: Container(
        constraints: BoxConstraints(
          minWidth: widget.minWidth,
          minHeight: widget.minHeight,
        ),
        padding: widget.padding,
        alignment: widget.alignment,
        child: widget.child,
      ),
    );

    if (widget.shrinkWrap) {
      surface = Center(
        widthFactor: 1,
        heightFactor: 1,
        child: surface,
      );
    }

    if (_isFocused) {
      surface = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          border: Border.all(color: colors.borderFocused, width: 2.0),
        ),
        child: surface,
      );
    }

    return Semantics(
      button: widget.semanticButton,
      enabled: enabled,
      selected: widget.semanticSelected,
      label: widget.semanticLabel,
      excludeSemantics: widget.excludeSemantics && widget.semanticLabel != null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: widget.borderRadius,
          focusColor: colors.borderFocused.withValues(alpha: 0.25),
          onFocusChange: (focused) {
            if (_isFocused != focused) {
              setState(() => _isFocused = focused);
            }
          },
          child: surface,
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
