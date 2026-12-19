import '../models/dose_log.dart';
import '../models/medicine.dart';
import 'calendar_date.dart';

/// Shared adherence metrics calculated identically across Medicine stats and ActivityLog filters.
class AdherenceSummary {
  final int? percentage;
  final int taken;
  final int snoozed;
  final int skipped;
  final int missed;
  final int scheduled;

  const AdherenceSummary({
    required this.percentage,
    required this.taken,
    required this.snoozed,
    required this.skipped,
    required this.missed,
    required this.scheduled,
  });

  Map<String, dynamic> toMap() => {
        'score': percentage,
        'taken': taken,
        'snoozed': snoozed,
        'skipped': skipped,
        'missed': missed,
        'scheduled': scheduled,
      };
}

/// Computes adherence rates while skipping pre-creation morning slots and excusing today's active snoozes.
class AdherenceCalculator {
  const AdherenceCalculator();

  /// Calculates adherence across `[rangeStart, rangeEndExclusive)` relative to [referenceTime].
  AdherenceSummary calculate({
    required List<Medicine> medicines,
    required List<DoseLog> doseLogs,
    required DateTime rangeStart,
    required DateTime rangeEndExclusive,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final normalizedStart = CalendarDate.startOfDay(rangeStart);
    final todayStart = CalendarDate.startOfDay(now);

    final rangeLogs = doseLogs
        .where(
          (l) =>
              !l.timestamp.isBefore(normalizedStart) &&
              l.timestamp.isBefore(rangeEndExclusive),
        )
        .toList();

    int taken = 0;
    int snoozed = 0;
    int skipped = 0;

    final resolvedCountByMedDay = <String, int>{};
    final snoozedCountByMedDay = <String, int>{};

    for (final log in rangeLogs) {
      final act = log.action.toLowerCase();
      final key = _dayKey(log.medicineId, log.timestamp);
      if (act == 'taken') {
        taken++;
        resolvedCountByMedDay[key] = (resolvedCountByMedDay[key] ?? 0) + 1;
      } else if (act == 'skip' || act == 'skipped') {
        skipped++;
        resolvedCountByMedDay[key] = (resolvedCountByMedDay[key] ?? 0) + 1;
      } else if (act == 'snooze' || act == 'snoozed') {
        snoozed++;
        snoozedCountByMedDay[key] = (snoozedCountByMedDay[key] ?? 0) + 1;
      }
    }

    int unloggedMissed = 0;
    final lastDayInclusive = CalendarDate.startOfDay(
      rangeEndExclusive.subtract(const Duration(milliseconds: 1)),
    );
    final effectiveEndDay =
        lastDayInclusive.isAfter(todayStart) ? todayStart : lastDayInclusive;

    for (final med in medicines) {
      if (!med.isActive || med.isAsNeeded) continue;
      final medStartDay = CalendarDate.startOfDay(med.createdAt);

      var day = normalizedStart;
      while (!day.isAfter(effectiveEndDay)) {
        if (!day.isBefore(medStartDay) && med.isScheduledOn(day)) {
          final dueSlots = med
              .scheduledSlotsOn(day)
              .where(
                (dueAt) =>
                    !dueAt.isBefore(med.createdAt) && !dueAt.isAfter(now),
              )
              .toList();

          if (dueSlots.isNotEmpty) {
            final key = _dayKey(med.id, day);
            final resolved = resolvedCountByMedDay[key] ?? 0;
            // Active snoozes only excuse doses scheduled on the current calendar day.
            final excusedSnoozes =
                CalendarDate.isSameDay(day, now) ? (snoozedCountByMedDay[key] ?? 0) : 0;
            final missedForDay =
                (dueSlots.length - resolved - excusedSnoozes).clamp(0, dueSlots.length);
            unloggedMissed += missedForDay;
          }
        }
        day = CalendarDate.addDays(day, 1);
      }
    }

    final denominator = taken + skipped + unloggedMissed;
    final int? percentage =
        denominator > 0 ? ((taken / denominator) * 100).round() : null;

    return AdherenceSummary(
      percentage: percentage,
      taken: taken,
      snoozed: snoozed,
      skipped: skipped,
      missed: unloggedMissed,
      scheduled: denominator,
    );
  }

  static String _dayKey(String medId, DateTime dt) =>
      '$medId|${CalendarDate.dayKey(dt)}';
}
