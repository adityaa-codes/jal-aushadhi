import 'package:intl/intl.dart';
import '../../../domain/models/clock_time.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/utils/calendar_date.dart';

/// Computes meal digestion buffer windows around breakfast, lunch, and dinner.
class MealBufferCalculator {
  const MealBufferCalculator();

  /// Resolves `"HH:mm"` onto the same local calendar day as [date].
  DateTime parseTime(String hhmm, DateTime date) => ClockTime.parse(hhmm).onDate(date);

  /// Formats a human-readable `"HH:mm - HH:mm · meal digestion pause"` interval label.
  String formatPauseLabel(
    DateTime mealTime,
    String mealName, {
    required int pauseBeforeMinutes,
    required int pauseAfterMinutes,
  }) {
    final fmt = DateFormat('HH:mm');
    final start = mealTime.subtract(Duration(minutes: pauseBeforeMinutes));
    final end = mealTime.add(Duration(minutes: pauseAfterMinutes));
    return '${fmt.format(start)} - ${fmt.format(end)} · $mealName digestion pause';
  }

  /// Checks whether [dt] falls inside any configured pre-meal or post-meal fluid pause.
  bool isMealPause(DateTime dt, UserSettings settings) {
    final beforeMin = settings.pauseBeforeMealMinutes;
    final afterMin = settings.pauseAfterMealMinutes;

    for (final dayOffset in const [0, -1]) {
      final baseDay = CalendarDate.addDays(dt, dayOffset);
      final meals = [
        parseTime(settings.breakfastTime, baseDay),
        parseTime(settings.lunchTime, baseDay),
        parseTime(settings.dinnerTime, baseDay),
      ];
      for (final meal in meals) {
        final start = meal.subtract(Duration(minutes: beforeMin));
        final end = meal.add(Duration(minutes: afterMin));
        if (!dt.isBefore(start) && !dt.isAfter(end)) {
          return true;
        }
      }
    }
    return false;
  }
}
