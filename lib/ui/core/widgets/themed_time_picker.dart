import 'package:material_ui/material_ui.dart';
import '../../../domain/models/clock_time.dart';
import '../theme/app_colors.dart';

/// Shows a theme-aligned 24-hour time picker returning the picked [TimeOfDay].
Future<TimeOfDay?> showThemedTimeOfDayPicker(
  BuildContext context, {
  required TimeOfDay initialTime,
  String? helpText,
}) async {
  final colors = AppColors.of(context);

  return showTimePicker(
    context: context,
    initialTime: initialTime,
    helpText: helpText,
    builder: (pickerContext, child) {
      return Theme(
        data: Theme.of(pickerContext).copyWith(
          colorScheme: Theme.of(pickerContext).colorScheme.copyWith(
                primary: colors.slateBlue,
                onPrimary: colors.onPrimary,
                primaryContainer: colors.slateBlueMuted,
                onPrimaryContainer: colors.slateBlueLight,
                tertiaryContainer: colors.sageMuted,
                onTertiaryContainer: colors.sageLight,
                surface: colors.surface,
                surfaceContainerHigh: colors.surface,
                surfaceContainerHighest: colors.surfaceElevated,
                onSurface: colors.textPrimary,
                onSurfaceVariant: colors.textSecondary,
                outline: colors.border,
                error: colors.alertRed,
                onError: colors.onPrimary,
              ),
        ),
        child: child!,
      );
    },
  );
}

/// Shows a theme-aligned 24-hour time picker dialog adapting to current brightness.
Future<void> showThemedTimePicker(
  BuildContext context, {
  required String currentHhMm,
  required ValueChanged<String> onSelected,
}) async {
  final parsed = ClockTime.parse(currentHhMm);
  final initial = TimeOfDay(hour: parsed.hour, minute: parsed.minute);
  final picked = await showThemedTimeOfDayPicker(context, initialTime: initial);
  if (picked == null || !context.mounted) return;

  final formatted =
      '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  onSelected(formatted);
}
