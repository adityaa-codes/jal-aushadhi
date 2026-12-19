import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../data/services/vibration_service.dart';
import '../theme/app_colors.dart';
import 'vibration_scope.dart';

/// Tactile, keyboard- and switch-accessible interactive container with visible focus ring.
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
    this.scaleFactor = 0.96,
    this.enableHaptics = true,
    this.vibrationService,
    this.onHaptic,
    this.semanticLabel,
  });

  @override
  State<TactilePressable> createState() => _TactilePressableState();
}

class _TactilePressableState extends State<TactilePressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _opacityAnimation;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 60),
      reverseDuration: const Duration(milliseconds: 140),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: widget.scaleFactor).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeIn,
        reverseCurve: Curves.easeOutBack,
      ),
    );
    _opacityAnimation = Tween<double>(begin: 1.0, end: 0.88).animate(
      CurvedAnimation(parent: _controller, curve: Curves.linear),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
    if (fromKeyboard) {
      _playTapHaptic();
    }
    widget.onTap!();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap == null) return;
    _playTapHaptic();
    if (!MediaQuery.disableAnimationsOf(context)) {
      _controller.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 0.0;
    } else {
      _controller.reverse();
    }
  }

  void _onTapCancel() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 0.0;
    } else {
      _controller.reverse();
    }
  }

  void _handleLongPress() {
    if (widget.onLongPress == null) return;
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
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress == null ? null : _handleLongPress,
      child: disableAnimations
          ? widget.child
          : AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return Transform.scale(
                  scale: _scaleAnimation.value,
                  child: Opacity(
                    opacity: _opacityAnimation.value,
                    child: child,
                  ),
                );
              },
              child: widget.child,
            ),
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
      enabled: widget.onTap != null || widget.onLongPress != null,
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
        enabled: widget.onTap != null || widget.onLongPress != null,
        label: widget.semanticLabel,
        excludeSemantics: widget.semanticLabel != null,
        onTap: widget.onTap == null ? null : () => _triggerTap(),
        onLongPress: widget.onLongPress == null ? null : _handleLongPress,
        child: content,
      ),
    );
  }
}
