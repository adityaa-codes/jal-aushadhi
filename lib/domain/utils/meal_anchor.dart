import '../models/clock_time.dart';
import '../models/medicine.dart';
import '../models/user_settings.dart';

/// Supported meal-anchored reminder presets mapped from [UserSettings].
enum MealAnchor {
  beforeBreakfast(
    'before_breakfast',
    'before breakfast',
    'before',
    'breakfast',
    'before food',
  ),
  afterBreakfast(
    'after_breakfast',
    'after breakfast',
    'after',
    'breakfast',
    'after food',
  ),
  beforeLunch(
    'before_lunch',
    'before lunch',
    'before',
    'lunch',
    'before food',
  ),
  afterLunch(
    'after_lunch',
    'after lunch',
    'after',
    'lunch',
    'after food',
  ),
  beforeDinner(
    'before_dinner',
    'before dinner',
    'before',
    'dinner',
    'before food',
  ),
  afterDinner(
    'after_dinner',
    'after dinner',
    'after',
    'dinner',
    'after food',
  );

  const MealAnchor(
    this.id,
    this.label,
    this.shortLabel,
    this.group,
    this.defaultFoodTiming,
  );

  final String id;
  final String label;
  final String shortLabel;
  final String group;
  final String defaultFoodTiming;

  /// Resolves a persisted anchor identifier, mapping legacy `with_lunch` to [afterLunch].
  static MealAnchor? fromId(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'with_lunch') return MealAnchor.afterLunch;
    for (final anchor in MealAnchor.values) {
      if (anchor.id == normalized) return anchor;
    }
    return null;
  }

  /// Computes the 24-hour `HH:mm` clock time for this anchor using the user's meal schedule.
  String resolveTime(UserSettings settings) {
    return switch (this) {
      MealAnchor.beforeBreakfast => _shiftHhMm(settings.breakfastTime, -30),
      MealAnchor.afterBreakfast => _shiftHhMm(settings.breakfastTime, 30),
      MealAnchor.beforeLunch => _shiftHhMm(settings.lunchTime, -30),
      MealAnchor.afterLunch => _shiftHhMm(settings.lunchTime, 30),
      MealAnchor.beforeDinner => _shiftHhMm(settings.dinnerTime, -30),
      MealAnchor.afterDinner => _shiftHhMm(settings.dinnerTime, 30),
    };
  }

  static String _shiftHhMm(String hhmm, int deltaMinutes) {
    final clock = ClockTime.parse(hhmm);
    final total = (clock.hour * 60 + clock.minute + deltaMinutes) % (24 * 60);
    final normalized = total < 0 ? total + 24 * 60 : total;
    return ClockTime(normalized ~/ 60, normalized % 60).format24h();
  }
}

/// Routine time windows used to group daily doses on the `today` screen.
enum DoseWindow {
  morning('morning'),
  afternoon('afternoon'),
  evening('evening');

  const DoseWindow(this.label);
  final String label;

  /// Maps a 24-hour `HH:mm` dose time into `morning`, `afternoon`, or `evening`.
  static DoseWindow forTime(String scheduledTime) {
    final hour = ClockTime.parse(scheduledTime).hour;
    if (hour < 12) return DoseWindow.morning;
    if (hour < 17) return DoseWindow.afternoon;
    return DoseWindow.evening;
  }

  /// Maps a medicine to its primary routine window.
  static DoseWindow forMedicine(Medicine med) => forTime(med.scheduledTime);
}

/// Returns unit chips matched to the chosen physical [format].
List<String> allowedUnitsForFormat(String format) {
  return switch (format.trim().toLowerCase()) {
    'capsule' => const ['mg', 'mcg', 'iu', 'caps'],
    'drops' => const ['drops', 'iu', 'ml', 'mcg'],
    'syrup' => const ['ml', 'mg', 'tsp'],
    _ => const ['mg', 'mcg', 'iu', 'tabs'],
  };
}

/// Returns the default unit for a given [format] when switching formats.
String defaultUnitForFormat(String format) {
  return switch (format.trim().toLowerCase()) {
    'drops' => 'drops',
    'syrup' => 'ml',
    _ => 'mg',
  };
}

/// Returns a short pack label (`strip` or `bottle`) matching the medicine format.
String packLabelForFormat(String format) {
  return switch (format.trim().toLowerCase()) {
    'pill' => 'strip',
    _ => 'bottle',
  };
}

/// Pluralized container unit label for refill copy (lowercase).
String stockUnitLabelForFormat(String format, {int count = 2}) {
  final single = count == 1;
  return switch (format.trim().toLowerCase()) {
    'capsule' => single ? 'capsule' : 'capsules',
    'drops' => single ? 'drop' : 'drops',
    'syrup' => 'ml',
    _ => single ? 'pill' : 'pills',
  };
}

/// Formats JSON maps into short lowercase human-readable key/value lines (never raw JSON).
List<String> formatReadableDiffLines(Map<String, dynamic> data) {
  final lines = <String>[];
  const labels = {
    'name': 'name',
    'dosage': 'dose',
    'unit': 'unit',
    'scheduledTime': 'time',
    'foodTiming': 'meal',
    'frequency': 'repeat',
    'currentStock': 'stock',
    'isCritical': 'urgent',
    'customTargetWaterMl': 'water goal',
    'wakeTime': 'wake',
    'sleepTime': 'sleep',
    'breakfastTime': 'breakfast',
    'lunchTime': 'lunch',
    'dinnerTime': 'dinner',
    'pauseBeforeMealMinutes': 'before meal',
    'pauseAfterMealMinutes': 'after meal',
  };
  for (final entry in data.entries) {
    final label = labels[entry.key];
    if (label == null || entry.value == null) continue;
    final raw = entry.value;
    final formatted = switch (entry.key) {
      'isCritical' => raw == true || raw == 1 ? 'yes' : 'no',
      'customTargetWaterMl' => '$raw ml',
      'pauseBeforeMealMinutes' || 'pauseAfterMealMinutes' => '${raw}m',
      _ => raw.toString().toLowerCase(),
    };
    lines.add('$label: $formatted');
  }
  return lines;
}
