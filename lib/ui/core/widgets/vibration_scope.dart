import 'package:material_ui/material_ui.dart';
import '../../../data/services/vibration_service.dart';

/// Provides the scoped [VibrationService] down the widget tree without static singletons.
class VibrationScope extends InheritedWidget {
  final VibrationService vibrationService;

  const VibrationScope({
    super.key,
    required this.vibrationService,
    required super.child,
  });

  static VibrationService? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<VibrationScope>()
        ?.vibrationService;
  }

  @override
  bool updateShouldNotify(VibrationScope oldWidget) =>
      !identical(vibrationService, oldWidget.vibrationService);
}
