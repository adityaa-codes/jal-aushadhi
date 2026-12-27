import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import 'vibration_scope.dart';

/// Accessible interactive container with crisp press highlight, press-down haptics,
/// keyboard Enter/Space support, and a 2px focus ring (no rubbery scale/opacity lag).
class TactilePressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleFactor;
  final bool enableHaptics;
  final VibrationService? vibrationService;
  final VoidCallback? onHaptic;
  final String? semanticLabel;

  const TactilePressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleFactor = 1.0,
    this.enableHaptics = true,
    this.vibrationService,
    this.onHaptic,
    this.semanticLabel,
  });

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable> {
  bool _isFocused = false;
  bool _isPressed = false;
  bool _hapticFiredForPress = false;

  void _playTapHaptic() {
    if (!widget.enableHaptics) return;
    if (widget.onHaptic != null) {
      widget.onHaptic!();
      return;
    }
    final scoped = widget.vibrationService ?? VibrationScope.maybeOf(context);
    scoped?.tap();
  }

  void _playSelectionHaptic() {
    if (!widget.enableHaptics) return;
    if (widget.onHaptic != null) {
      widget.onHaptic!();
      return;
    }
    final scoped = widget.vibrationService ?? VibrationScope.maybeOf(context);
    scoped?.selection();
  }

  void _triggerTap({bool fromKeyboard = false}) {
    if (widget.onTap == null) return;
    if (fromKeyboard || !_hapticFiredForPress) {
      _playTapHaptic();
    }
    _hapticFiredForPress = false;
    widget.onTap!();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap == null) return;
    _hapticFiredForPress = true;
    _playTapHaptic();
    if (!_isPressed) {
      setState(() => _isPressed = true);
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _onTapCancel() {
    _hapticFiredForPress = false;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _handleLongPress() {
    if (widget.onLongPress == null) return;
    _hapticFiredForPress = false;
    _playSelectionHaptic();
    widget.onLongPress!();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onTap != null || widget.onLongPress != null;
    if (!isEnabled) {
      if (widget.semanticLabel != null) {
        return Semantics(
          button: true,
          enabled: false,
          label: widget.semanticLabel,
          excludeSemantics: true,
          child: widget.child,
        );
      }
      return widget.child;
    }

    final colors = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.onTap == null ? null : _triggerTap,
      onLongPress: widget.onLongPress == null ? null : _handleLongPress,
      child: _isPressed
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                color: colors.textPrimary.withValues(alpha: isDark ? 0.10 : 0.07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: widget.child,
            )
          : widget.child,
    );

    if (_isFocused) {
      content = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.borderFocused, width: 2),
        ),
        child: content,
      );
    }

    return FocusableActionDetector(
      enabled: isEnabled,
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (focused) {
        if (_isFocused != focused) {
          setState(() => _isFocused = focused);
        }
      },
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      },
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _triggerTap(fromKeyboard: true);
            return null;
          },
        ),
      },
      child: Semantics(
        button: true,
        enabled: isEnabled,
        label: widget.semanticLabel,
        excludeSemantics: widget.semanticLabel != null,
        onTap: widget.onTap == null ? null : () => _triggerTap(),
        onLongPress: widget.onLongPress == null ? null : _handleLongPress,
        child: content,
      ),
    );
  }
}
