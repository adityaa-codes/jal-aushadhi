import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Shows a theme-aligned 24-hour time picker returning the picked [TimeOfDay].
Future<TimeOfDay?> showThemedTimeOfDayPicker(
  BuildContext context, {
  required TimeOfDay initialTime,
}) async {
  final colors = AppColors.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return showTimePicker(
    context: context,
    initialTime: initialTime,
    builder: (pickerContext, child) {
      return Theme(
        data: Theme.of(pickerContext).copyWith(
          colorScheme: isDark
              ? ColorScheme.dark(
                  primary: colors.slateBlue,
                  surface: colors.surface,
                  onSurface: colors.textPrimary,
                )
              : ColorScheme.light(
                  primary: colors.slateBlue,
                  surface: colors.surface,
                  onSurface: colors.textPrimary,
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
  final parts = currentHhMm.split(':');
  final initial = TimeOfDay(
    hour: int.tryParse(parts[0]) ?? 8,
    minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
  );
  final picked = await showThemedTimeOfDayPicker(context, initialTime: initial);

  if (picked != null) {
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    onSelected(formatted);
  }
}
