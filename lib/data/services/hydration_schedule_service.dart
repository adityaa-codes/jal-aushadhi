import 'package:intl/intl.dart';
import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';

class SmartHydrationSlot {
  final int id;
  final String label;
  final DateTime time;
  final String scheduledTime; // "HH:mm"
  final int recommendedMl;
  final int baselineMl;
  final bool isBuffer;
  final String? bufferLabel;
  final bool isLogged;
  final WaterLog? matchedLog;
  final bool isCurrent;
  final bool isMissed;
  final bool isCatchUp;
  final String note;

  const SmartHydrationSlot({
    required this.id,
    required this.label,
    required this.time,
    required this.scheduledTime,
    required this.recommendedMl,
    this.baselineMl = 250,
    this.isBuffer = false,
    this.bufferLabel,
    this.isLogged = false,
    this.matchedLog,
    this.isCurrent = false,
    this.isMissed = false,
    this.isCatchUp = false,
    this.note = '',
  });

  SmartHydrationSlot copyWith({
    bool? isLogged,
    WaterLog? matchedLog,
    bool? isCurrent,
    bool? isMissed,
    bool? isCatchUp,
    int? recommendedMl,
    int? baselineMl,
  }) {
    return SmartHydrationSlot(
      id: id,
      label: label,
      time: time,
      scheduledTime: scheduledTime,
      recommendedMl: recommendedMl ?? this.recommendedMl,
      baselineMl: baselineMl ?? this.baselineMl,
      isBuffer: isBuffer,
      bufferLabel: bufferLabel,
      isLogged: isLogged ?? this.isLogged,
      matchedLog: matchedLog ?? this.matchedLog,
      isCurrent: isCurrent ?? this.isCurrent,
      isMissed: isMissed ?? this.isMissed,
      isCatchUp: isCatchUp ?? this.isCatchUp,
      note: note,
    );
  }
}

class _RawCandidate {
  final int id;
  final String label;
  final DateTime time;
  final double weight;
  final bool isBuffer;
  final String? bufferLabel;
  final String note;
  final bool isCatchUp;

  _RawCandidate({
    required this.id,
    required this.label,
    required this.time,
    this.weight = 1.0,
    this.isBuffer = false,
    this.bufferLabel,
    this.note = '',
    this.isCatchUp = false,
  });
}

class HydrationScheduleService {
  HydrationScheduleService();
  static HydrationScheduleService instance = HydrationScheduleService();

  /// Parse "HH:mm" on [date]
  DateTime parseTime(String hhmm, DateTime date) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts[0]) ?? 8;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  /// Checks whether [dt] is inside any meal pause window (pre or post meal buffer)
  bool isMealPause(DateTime dt, UserSettings settings) {
    final beforeMin = settings.pauseBeforeMealMinutes;
    final afterMin = settings.pauseAfterMealMinutes;

    for (final dayOffset in const [0, -1]) {
      final baseDay = DateTime(dt.year, dt.month, dt.day).add(Duration(days: dayOffset));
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

  /// Dynamically computes science-backed hydration schedule that:
  /// 1. Covers 100% of settings.effectiveDailyTargetMl.
  /// 2. Dynamically adapts to missed/unlogged morning water by recalibrating
  ///    remaining active slots so the daily target is reached by bedtime.
  /// 3. Protects digestion via meal pauses and tapers near bedtime to prevent nocturia.
  List<SmartHydrationSlot> generateSchedule({
    required UserSettings settings,
    List<WaterLog> todayLogs = const [],
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String fmt(DateTime dt) => DateFormat('HH:mm').format(dt);

    final wake = parseTime(settings.wakeTime, today);
    var bfast = parseTime(settings.breakfastTime, today);
    if (bfast.isBefore(wake)) bfast = bfast.add(const Duration(days: 1));
    var lunch = parseTime(settings.lunchTime, today);
    if (lunch.isBefore(bfast)) lunch = lunch.add(const Duration(days: 1));
    var dinner = parseTime(settings.dinnerTime, today);
    if (dinner.isBefore(lunch)) dinner = dinner.add(const Duration(days: 1));
    var sleep = parseTime(settings.sleepTime, today);
    while (!sleep.isAfter(wake) || sleep.isBefore(dinner)) {
      sleep = sleep.add(const Duration(days: 1));
    }

    final pauseBeforeMin = settings.pauseBeforeMealMinutes;
    final pauseAfterMin = settings.pauseAfterMealMinutes;
    final targetMl = settings.effectiveDailyTargetMl.clamp(
      UserSettings.minDailyTargetMl,
      UserSettings.maxDailyTargetMl,
    );
    final preMealPrefix = pauseBeforeMin > 0 ? '${pauseBeforeMin}m pre-meal · ' : 'pre-meal · ';

    String pauseLabel(DateTime meal, String name) {
      final start = meal.subtract(Duration(minutes: pauseBeforeMin));
      final end = meal.add(Duration(minutes: pauseAfterMin));
      return '${fmt(start)} - ${fmt(end)} · $name digestion pause';
    }

    final candidates = <_RawCandidate>[];
    int nextId = 101;

    // 1. Wake-up kickstart: Rehydrates cells after 7-8 hours of nocturnal dehydration
    candidates.add(_RawCandidate(
      id: nextId++,
      label: 'wake-up',
      time: wake,
      weight: 1.35, // High morning weight
      note: 'morning kickstart · activate metabolism & rehydrate',
    ));

    // Pre-breakfast (if gap between wake & breakfast buffer is at least 45 mins)
    final bfastBufferStart = bfast.subtract(Duration(minutes: pauseBeforeMin));
    if (bfastBufferStart.difference(wake).inMinutes >= 45) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'pre-breakfast',
        time: bfastBufferStart,
        weight: 1.0,
        note: '${preMealPrefix}prepares stomach enzymes',
      ));
    }

    // Breakfast Digestion Pause Buffer
    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'digestion pause',
        time: bfast,
        isBuffer: true,
        bufferLabel: pauseLabel(bfast, 'breakfast'),
      ));
    }

    // Morning interval between post-breakfast and pre-lunch
    final bfastBufferEnd = bfast.add(Duration(minutes: pauseAfterMin));
    final lunchBufferStart = lunch.subtract(Duration(minutes: pauseBeforeMin));
    final morningSpanMin = lunchBufferStart.difference(bfastBufferEnd).inMinutes;

    if (morningSpanMin >= 180) {
      final step = morningSpanMin ~/ 3;
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'mid-morning',
        time: bfastBufferEnd.add(Duration(minutes: step)),
        weight: 1.0,
        note: 'mid-morning cellular hydration',
      ));
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'late-morning',
        time: bfastBufferEnd.add(Duration(minutes: step * 2)),
        weight: 1.0,
        note: 'sustained energy & focus boost',
      ));
    } else if (morningSpanMin >= 60) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'mid-morning',
        time: bfastBufferEnd.add(Duration(minutes: morningSpanMin ~/ 2)),
        weight: 1.0,
        note: 'mid-morning cellular hydration',
      ));
    }

    // Pre-lunch (skip if overlapping with breakfast post-meal pause)
    if (!lunchBufferStart.isBefore(bfastBufferEnd)) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'pre-lunch',
        time: lunchBufferStart,
        weight: 1.15,
        note: '${preMealPrefix}supports satiety & digestion',
      ));
    }

    // Lunch Digestion Pause Buffer
    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'digestion pause',
        time: lunch,
        isBuffer: true,
        bufferLabel: pauseLabel(lunch, 'lunch'),
      ));
    }

    // Afternoon intervals between post-lunch and pre-dinner
    final lunchBufferEnd = lunch.add(Duration(minutes: pauseAfterMin));
    final dinnerBufferStart = dinner.subtract(Duration(minutes: pauseBeforeMin));
    final afternoonSpanMin = dinnerBufferStart.difference(lunchBufferEnd).inMinutes;

    if (afternoonSpanMin >= 300) {
      final step = afternoonSpanMin ~/ 4;
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'early-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: step)),
        weight: 1.0,
        note: 'post-lunch mental alert & hydration',
      ));
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'mid-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: step * 2)),
        weight: 1.0,
        note: 'combats afternoon fatigue',
      ));
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'late-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: step * 3)),
        weight: 1.0,
        note: 'end-of-workday rehydration',
      ));
    } else if (afternoonSpanMin >= 180) {
      final step = afternoonSpanMin ~/ 3;
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'early-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: step)),
        weight: 1.0,
        note: 'early afternoon hydration',
      ));
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'late-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: step * 2)),
        weight: 1.0,
        note: 'late afternoon hydration',
      ));
    } else if (afternoonSpanMin >= 60) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'mid-afternoon',
        time: lunchBufferEnd.add(Duration(minutes: afternoonSpanMin ~/ 2)),
        weight: 1.0,
        note: 'afternoon steady hydration',
      ));
    }

    // Pre-dinner (skip if overlapping with lunch post-meal pause)
    if (!dinnerBufferStart.isBefore(lunchBufferEnd)) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'pre-dinner',
        time: dinnerBufferStart,
        weight: 1.15,
        note: '${preMealPrefix}supports digestive lining',
      ));
    }

    // Dinner Digestion Pause Buffer
    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'digestion pause',
        time: dinner,
        isBuffer: true,
        bufferLabel: pauseLabel(dinner, 'dinner'),
      ));
    }

    // Evening & Pre-sleep
    final dinnerBufferEnd = dinner.add(Duration(minutes: pauseAfterMin));
    final preSleepTime = sleep.subtract(const Duration(minutes: 60));
    final eveningSpanMin = preSleepTime.difference(dinnerBufferEnd).inMinutes;

    if (eveningSpanMin >= 75) {
      candidates.add(_RawCandidate(
        id: nextId++,
        label: 'evening',
        time: dinnerBufferEnd.add(Duration(minutes: eveningSpanMin ~/ 2)),
        weight: 0.85,
        note: 'gentle evening fluid intake',
      ));
    }

    // Pre-sleep taper (lower weight to avoid nocturia / sleep disruption)
    candidates.add(_RawCandidate(
      id: nextId++,
      label: 'pre-sleep',
      time: preSleepTime,
      weight: 0.65,
      note: '60m pre-sleep taper · avoids night-waking',
    ));

    // 1. Initial Baseline Allocation across whole day
    final initialDrinkingSlots = candidates.where((c) => !c.isBuffer).toList();
    final initialTotalWeight = initialDrinkingSlots.fold<double>(0.0, (sum, c) => sum + c.weight);
    final baselineMl = <int, int>{};
    final baseMinSlotMl = (targetMl / initialDrinkingSlots.length) < 150 ? 50 : 150;
    for (final slot in initialDrinkingSlots) {
      final portion = targetMl * (slot.weight / initialTotalWeight);
      final rounded = ((portion / 50).round() * 50).clamp(
        baseMinSlotMl,
        slot.label == 'pre-sleep' ? 250 : 500,
      );
      baselineMl[slot.id] = rounded;
    }
    _rebalanceAllocations(
      allocations: baselineMl,
      slots: initialDrinkingSlots,
      targetTotal: targetMl,
      maxNonPreSleepMl: 500,
      minSlotMl: baseMinSlotMl,
    );

    // 2. Log matching pass
    final matchedLogIds = <String>{};
    final slotMatches = <int, WaterLog>{};

    // 1st pass: Match by exact or partial mealContext
    for (int i = 0; i < candidates.length; i++) {
      final c = candidates[i];
      if (c.isBuffer) continue;
      for (final log in todayLogs) {
        if (matchedLogIds.contains(log.id)) continue;
        if (log.mealContext.toLowerCase().contains(c.label.toLowerCase())) {
          matchedLogIds.add(log.id);
          slotMatches[c.id] = log;
          break;
        }
      }
    }

    // 2nd pass: Match remaining by closest timestamp (within 45 mins)
    for (int i = 0; i < candidates.length; i++) {
      final c = candidates[i];
      if (c.isBuffer || slotMatches.containsKey(c.id)) continue;
      WaterLog? bestCandidate;
      int minDiff = 46;
      for (final log in todayLogs) {
        if (matchedLogIds.contains(log.id)) continue;
        final diff = (log.timestamp.difference(c.time).inMinutes).abs();
        if (diff <= 45 && diff < minDiff) {
          minDiff = diff;
          bestCandidate = log;
        }
      }
      if (bestCandidate != null) {
        matchedLogIds.add(bestCandidate.id);
        slotMatches[c.id] = bestCandidate;
      }
    }

    // 3. Smart Adaptive Recalibration
    final pastCutoff = now.subtract(const Duration(minutes: 30));
    final consumedMl = todayLogs.fold<int>(0, (sum, l) => sum + l.amountMl);
    final remainingDeficit = (targetMl - consumedMl).clamp(0, targetMl);

    // Identify active remaining unlogged slots vs missed past slots
    var activeRemaining = candidates.where((c) => !c.isBuffer && !slotMatches.containsKey(c.id) && !c.time.isBefore(pastCutoff)).toList();
    final missedSlots = candidates.where((c) => !c.isBuffer && !slotMatches.containsKey(c.id) && c.time.isBefore(pastCutoff)).toList();

    // Check if adaptive densification is needed
    if (activeRemaining.isNotEmpty && missedSlots.isNotEmpty && (remainingDeficit / activeRemaining.length) > 420) {
      final extraSlots = <_RawCandidate>[];
      for (int i = 0; i < activeRemaining.length - 1; i++) {
        final a = activeRemaining[i];
        final b = activeRemaining[i + 1];
        if (b.label == 'pre-sleep') continue; // don't crowd bedtime
        final gap = b.time.difference(a.time).inMinutes;
        if (gap >= 80) {
          final midTime = a.time.add(Duration(minutes: gap ~/ 2));
          if (!isMealPause(midTime, settings)) {
            extraSlots.add(_RawCandidate(
              id: nextId++,
              label: '${a.label} catch-up',
              time: midTime,
              weight: 0.95,
              note: 'adaptive catch-up interval',
              isCatchUp: true,
            ));
          }
        }
      }
      if (extraSlots.isNotEmpty) {
        candidates.addAll(extraSlots);
        candidates.sort((a, b) => a.time.compareTo(b.time));
        activeRemaining = candidates.where((c) => !c.isBuffer && !slotMatches.containsKey(c.id) && !c.time.isBefore(pastCutoff)).toList();
      }
    }

    // Allocate remainingDeficit proportionally across activeRemaining slots
    final allocatedMl = Map<int, int>.from(baselineMl);

    if (missedSlots.isNotEmpty || consumedMl > 0) {
      for (final m in missedSlots) {
        allocatedMl[m.id] = 0; // Past missed slot has 0 recommended ml (shifted forward)
      }

      for (final entry in slotMatches.entries) {
        allocatedMl[entry.key] = entry.value.amountMl;
      }

      if (remainingDeficit == 0) {
        for (final s in activeRemaining) {
          allocatedMl[s.id] = 0; // Target reached
        }
      } else if (activeRemaining.isNotEmpty) {
        final activeTotalWeight = activeRemaining.fold<double>(0.0, (sum, c) => sum + c.weight);
        final activeMinSlotMl = (remainingDeficit / activeRemaining.length) < 150 ? 50 : 150;

        for (final s in activeRemaining) {
          final portion = remainingDeficit * (s.weight / activeTotalWeight);
          int rounded = ((portion / 50).round() * 50);
          if (s.label == 'pre-sleep') {
            rounded = rounded.clamp(activeMinSlotMl, 250);
          } else {
            rounded = rounded.clamp(activeMinSlotMl, 450);
          }
          allocatedMl[s.id] = rounded;
        }

        _rebalanceAllocations(
          allocations: allocatedMl,
          slots: activeRemaining,
          targetTotal: remainingDeficit,
          maxNonPreSleepMl: 450,
          minSlotMl: activeMinSlotMl,
        );
      }
    }

    // Find non-buffer unlogged slot closest to `now` among active candidates
    int closestSlotId = -1;
    int minDiffMinutes = 999999;
    for (final c in candidates) {
      if (c.isBuffer || slotMatches.containsKey(c.id) || c.time.isBefore(pastCutoff)) continue;
      final diff = (now.difference(c.time).inMinutes).abs();
      if (diff < minDiffMinutes) {
        minDiffMinutes = diff;
        closestSlotId = c.id;
      }
    }

    // Build finalized SmartHydrationSlot list
    final result = <SmartHydrationSlot>[];
    for (final c in candidates) {
      if (c.isBuffer) {
        result.add(SmartHydrationSlot(
          id: c.id,
          label: c.label,
          time: c.time,
          scheduledTime: fmt(c.time),
          recommendedMl: 0,
          baselineMl: 0,
          isBuffer: true,
          bufferLabel: c.bufferLabel,
          note: c.note,
        ));
      } else {
        final matched = slotMatches[c.id];
        final isLogged = matched != null;
        final isMissed = !isLogged && c.time.isBefore(pastCutoff);
        final base = baselineMl[c.id] ?? 250;
        final recommended = allocatedMl[c.id] ?? (isMissed ? 0 : base);
        final isCatchUp = c.isCatchUp || (missedSlots.isNotEmpty && !isMissed && !isLogged && recommended > base);

        result.add(SmartHydrationSlot(
          id: c.id,
          label: c.label,
          time: c.time,
          scheduledTime: fmt(c.time),
          recommendedMl: recommended,
          baselineMl: base,
          isBuffer: false,
          isLogged: isLogged,
          matchedLog: matched,
          isCurrent: (c.id == closestSlotId) && !isLogged && !isMissed,
          isMissed: isMissed,
          isCatchUp: isCatchUp,
          note: isMissed ? 'missed schedule' : (isCatchUp ? '⚡ adaptive catch-up' : c.note),
        ));
      }
    }

    return result;
  }

  /// Finds the next unlogged upcoming drinking slot from `now`
  SmartHydrationSlot? getNextUpcomingSlot(List<SmartHydrationSlot> slots, [DateTime? referenceTime]) {
    final now = referenceTime ?? DateTime.now();
    final pastCutoff = now.subtract(const Duration(minutes: 30));

    // Return the first active unlogged slot that is current or upcoming
    for (final s in slots) {
      if (!s.isBuffer && !s.isLogged && !s.isMissed && !s.time.isBefore(pastCutoff)) {
        return s;
      }
    }
    return null;
  }

  /// Balances [allocations] across [slots] so their sum equals [targetTotal]
  /// without oscillating on non-50-ml deficits and preserving the 250 ml pre-sleep cap.
  void _rebalanceAllocations({
    required Map<int, int> allocations,
    required List<_RawCandidate> slots,
    required int targetTotal,
    required int maxNonPreSleepMl,
    required int minSlotMl,
  }) {
    if (slots.isEmpty) return;
    int currentSum = slots.fold<int>(0, (sum, s) => sum + (allocations[s.id] ?? 0));
    int delta = targetTotal - currentSum;
    if (delta == 0) return;

    final ordered = List<_RawCandidate>.from(slots)
      ..sort((a, b) {
        if (a.label == 'pre-sleep' && b.label != 'pre-sleep') return 1;
        if (b.label == 'pre-sleep' && a.label != 'pre-sleep') return -1;
        return b.weight.compareTo(a.weight);
      });

    int capFor(_RawCandidate slot, int nonPreSleepCap) =>
        slot.label == 'pre-sleep' ? 250 : nonPreSleepCap;

    void adjustStepPass(int stepSize, int upperCap) {
      bool progressed = true;
      while (delta.abs() >= stepSize && progressed) {
        progressed = false;
        for (final slot in ordered) {
          if (delta.abs() < stepSize) break;
          final current = allocations[slot.id] ?? minSlotMl;
          if (delta > 0 && current + stepSize <= capFor(slot, upperCap)) {
            allocations[slot.id] = current + stepSize;
            delta -= stepSize;
            progressed = true;
          } else if (delta < 0 && current - stepSize >= minSlotMl) {
            allocations[slot.id] = current - stepSize;
            delta += stepSize;
            progressed = true;
          }
        }
      }
    }

    adjustStepPass(50, maxNonPreSleepMl);
    if (delta.abs() >= 50 && maxNonPreSleepMl < 650) {
      adjustStepPass(50, 650);
    }

    if (delta != 0) {
      for (final slot in ordered) {
        if (delta == 0) break;
        final current = allocations[slot.id] ?? 0;
        final maxCap = capFor(slot, 650);
        if (delta > 0) {
          final room = maxCap - current;
          final add = delta < room ? delta : room;
          if (add > 0) {
            allocations[slot.id] = current + add;
            delta -= add;
          }
        } else {
          final room = current - minSlotMl;
          final sub = (-delta) < room ? (-delta) : room;
          if (sub > 0) {
            allocations[slot.id] = current - sub;
            delta += sub;
          }
        }
      }
    }
  }
}
