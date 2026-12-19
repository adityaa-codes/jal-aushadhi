import '../../../domain/models/clock_time.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/utils/calendar_date.dart';

/// Validated circadian timeline window plus any detected ordering violations.
class CircadianScheduleWindow {
  final DateTime wake;
  final DateTime breakfast;
  final DateTime lunch;
  final DateTime dinner;
  final DateTime sleep;
  final List<String> validationIssues;

  const CircadianScheduleWindow({
    required this.wake,
    required this.breakfast,
    required this.lunch,
    required this.dinner,
    required this.sleep,
    this.validationIssues = const [],
  });

  bool get isValid => validationIssues.isEmpty;
}

/// Parses circadian anchor times and detects out-of-order meal/sleep configurations explicitly.
class CircadianInputValidator {
  const CircadianInputValidator();

  /// Validates and resolves circadian times onto [baseDay] without hiding meal inversions via +24h shifts.
  CircadianScheduleWindow resolve(UserSettings settings, DateTime baseDay) {
    final dayStart = CalendarDate.startOfDay(baseDay);
    final rawWake = ClockTime.parse(settings.wakeTime).onDate(dayStart);
    var rawBfast = ClockTime.parse(settings.breakfastTime).onDate(dayStart);
    var rawLunch = ClockTime.parse(settings.lunchTime).onDate(dayStart);
    var rawDinner = ClockTime.parse(settings.dinnerTime).onDate(dayStart);
    var rawSleep = ClockTime.parse(settings.sleepTime).onDate(dayStart);

    // Overnight sleep after midnight legitimately rolls into day + 1.
    if (!rawSleep.isAfter(rawWake)) {
      rawSleep = CalendarDate.shiftWallClockDays(rawSleep, 1);
    }

    final issues = <String>[];
    if (rawBfast.isBefore(rawWake)) {
      issues.add('breakfast (${settings.breakfastTime}) must be at or after wake-up (${settings.wakeTime})');
    }
    if (!rawLunch.isAfter(rawBfast)) {
      issues.add('lunch (${settings.lunchTime}) must be after breakfast (${settings.breakfastTime})');
    }
    if (!rawDinner.isAfter(rawLunch)) {
      issues.add('dinner (${settings.dinnerTime}) must be after lunch (${settings.lunchTime})');
    }
    if (!rawSleep.isAfter(rawDinner)) {
      issues.add('sleep time (${settings.sleepTime}) must be after dinner (${settings.dinnerTime})');
    }

    // Clamp inverted points defensively to monotonic day bounds so scheduler remains finite.
    if (rawBfast.isBefore(rawWake)) {
      rawBfast = rawWake;
    }
    if (!rawLunch.isAfter(rawBfast)) {
      rawLunch = rawBfast.add(const Duration(minutes: 60));
    }
    if (!rawDinner.isAfter(rawLunch)) {
      rawDinner = rawLunch.add(const Duration(minutes: 60));
    }
    if (!rawSleep.isAfter(rawDinner)) {
      rawSleep = rawDinner.add(const Duration(minutes: 90));
    }

    return CircadianScheduleWindow(
      wake: rawWake,
      breakfast: rawBfast,
      lunch: rawLunch,
      dinner: rawDinner,
      sleep: rawSleep,
      validationIssues: List.unmodifiable(issues),
    );
  }
}
