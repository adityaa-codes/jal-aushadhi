/// Calendar-day arithmetic helpers that avoid fixed-24-hour DST drift.
class CalendarDate {
  const CalendarDate._();

  /// Returns local midnight (`00:00:00.000`) for [date]'s calendar day.
  static DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

  /// Shifts [date] by [days] calendar days and returns local midnight on that day.
  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// Shifts [dateTime] by [days] calendar days while preserving its local wall-clock time.
  static DateTime shiftWallClockDays(DateTime dateTime, int days) => DateTime(
        dateTime.year,
        dateTime.month,
        dateTime.day + days,
        dateTime.hour,
        dateTime.minute,
        dateTime.second,
        dateTime.millisecond,
        dateTime.microsecond,
      );

  /// Returns true when [a] and [b] fall on the same local calendar day.
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Formats a stable `YYYY-M-D` map/index key for [date]'s local calendar day.
  static String dayKey(DateTime date) => '${date.year}-${date.month}-${date.day}';
}
