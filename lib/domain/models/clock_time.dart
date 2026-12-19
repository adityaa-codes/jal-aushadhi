/// Validated 24-hour wall-clock time (`00:00` through `23:59`) with safe clamping and parsing.
class const ClockTime(int hour, int minute) implements Comparable<ClockTime> {
  final int hour;
  final int minute;

  this
      : hour = hour < 0 ? 0 : (hour > 23 ? 23 : hour),
        minute = minute < 0 ? 0 : (minute > 59 ? 59 : minute);

  /// Strictly parses an `"HH:mm"` string without clamping out-of-range fields.
  ///
  /// Returns `null` when [raw] does not match a valid `0..23` hour and `0..59` minute.
  static ClockTime? tryParse(String raw) {
    final parts = raw.trim().split(':');
    return switch (parts) {
      [final rawH, final rawM] => switch ((
          int.tryParse(rawH.trim()),
          int.tryParse(rawM.trim()),
        )) {
          (final int h, final int m) when h >= 0 && h <= 23 && m >= 0 && m <= 59 =>
            ClockTime(h, m),
          _ => null,
        },
      _ => null,
    };
  }

  /// Parses [raw] into a bounded [ClockTime], clamping numeric overflow or returning [fallback]
  /// when tokens are non-numeric or empty.
  factory ClockTime.parse(
    String raw, {
    ClockTime fallback = const ClockTime(8, 0),
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    final parts = trimmed.split(':');
    return switch (parts) {
      [final rawH, final rawM] => switch ((
          int.tryParse(rawH.trim()),
          int.tryParse(rawM.trim()),
        )) {
          (final int h, final int m) => ClockTime(h, m),
          _ => fallback,
        },
      [final rawH] => switch (int.tryParse(rawH.trim())) {
          final int h => ClockTime(h, 0),
          null => fallback,
        },
      _ => fallback,
    };
  }

  /// Total minutes elapsed since midnight (`0..1439`).
  int get totalMinutes => hour * 60 + minute;

  /// Resolves this wall-clock time onto [date]'s local calendar day plus [dayOffset] calendar days.
  DateTime onDate(DateTime date, [int dayOffset = 0]) {
    return DateTime(date.year, date.month, date.day + dayOffset, hour, minute);
  }

  /// Formats this clock time as zero-padded 24-hour `"HH:mm"`.
  String format24h() {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  int compareTo(ClockTime other) => totalMinutes.compareTo(other.totalMinutes);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ClockTime && hour == other.hour && minute == other.minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => format24h();
}
