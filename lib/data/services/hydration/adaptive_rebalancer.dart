import 'package:intl/intl.dart';
import '../../../domain/models/user_settings.dart';
import '../../../domain/models/water_log.dart';
import 'hydration_slot_generator.dart';
import 'meal_buffer_calculator.dart';
import 'smart_hydration_slot.dart';

/// Allocates baseline volumes, reconciles intake logs, injects catch-ups, and rebalances deficits.
class AdaptiveRebalancer {
  final MealBufferCalculator _bufferCalculator;

  const AdaptiveRebalancer({
    MealBufferCalculator bufferCalculator = const MealBufferCalculator(),
  }) : _bufferCalculator = bufferCalculator;

  /// Rebalances fluid allocations across [baseCandidates] and returns finalized sorted slots.
  List<SmartHydrationSlot> rebalance({
    required UserSettings settings,
    required List<HydrationSlotCandidate> baseCandidates,
    required List<WaterLog> todayLogs,
    required DateTime now,
  }) {
    final targetMl = settings.effectiveDailyTargetMl.clamp(
      UserSettings.minDailyTargetMl,
      UserSettings.maxDailyTargetMl,
    );
    final fmt = DateFormat('HH:mm');
    final candidates = List<HydrationSlotCandidate>.of(baseCandidates);
    candidates.sort((a, b) => a.time.compareTo(b.time));

    // 1. Baseline allocation across non-buffer slots.
    final initialDrinkingSlots = candidates.where((c) => !c.isBuffer).toList();
    final initialTotalWeight =
        initialDrinkingSlots.fold<double>(0.0, (sum, c) => sum + c.weight);
    final baselineMl = <int, int>{};
    final baseMinSlotMl =
        (targetMl / initialDrinkingSlots.length) < 150 ? 50 : 150;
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

    // 2. Two-pass intake log matching.
    final matchedLogIds = <String>{};
    final slotMatches = <int, WaterLog>{};

    for (final c in candidates) {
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

    for (final c in candidates) {
      if (c.isBuffer || slotMatches.containsKey(c.id)) continue;
      WaterLog? bestCandidate;
      int minDiff = 46;
      for (final log in todayLogs) {
        if (matchedLogIds.contains(log.id)) continue;
        final diff = log.timestamp.difference(c.time).inMinutes.abs();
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

    // 3. Adaptive deficit recalibration.
    final pastCutoff = now.subtract(const Duration(minutes: 30));
    final consumedMl = todayLogs.fold<int>(0, (sum, l) => sum + l.amountMl);
    final remainingDeficit = (targetMl - consumedMl).clamp(0, targetMl);

    var activeRemaining = candidates
        .where(
          (c) =>
              !c.isBuffer &&
              !slotMatches.containsKey(c.id) &&
              !c.time.isBefore(pastCutoff),
        )
        .toList();
    final missedSlots = candidates
        .where(
          (c) =>
              !c.isBuffer &&
              !slotMatches.containsKey(c.id) &&
              c.time.isBefore(pastCutoff),
        )
        .toList();

    if (activeRemaining.isNotEmpty &&
        missedSlots.isNotEmpty &&
        (remainingDeficit / activeRemaining.length) > 420) {
      final extraSlots = <HydrationSlotCandidate>[];
      int catchUpIndex = 0;
      for (int i = 0; i < activeRemaining.length - 1; i++) {
        final a = activeRemaining[i];
        final b = activeRemaining[i + 1];
        if (b.label == 'pre-sleep') continue;
        final gap = b.time.difference(a.time).inMinutes;
        if (gap >= 80) {
          final midTime = a.time.add(Duration(minutes: gap ~/ 2));
          if (!_bufferCalculator.isMealPause(midTime, settings)) {
            extraSlots.add(
              HydrationSlotCandidate(
                id: WaterSlotNotificationIds.catchUpIdAt(catchUpIndex++),
                label: '${a.label} catch-up',
                time: midTime,
                weight: 0.95,
                note: 'adaptive catch-up interval',
                isCatchUp: true,
              ),
            );
          }
        }
      }
      if (extraSlots.isNotEmpty) {
        candidates.addAll(extraSlots);
        candidates.sort((a, b) => a.time.compareTo(b.time));
        activeRemaining = candidates
            .where(
              (c) =>
                  !c.isBuffer &&
                  !slotMatches.containsKey(c.id) &&
                  !c.time.isBefore(pastCutoff),
            )
            .toList();
      }
    }

    final allocatedMl = Map<int, int>.from(baselineMl);
    if (missedSlots.isNotEmpty || consumedMl > 0) {
      for (final m in missedSlots) {
        allocatedMl[m.id] = 0;
      }
      for (final entry in slotMatches.entries) {
        allocatedMl[entry.key] = entry.value.amountMl;
      }

      if (remainingDeficit == 0) {
        for (final s in activeRemaining) {
          allocatedMl[s.id] = 0;
        }
      } else if (activeRemaining.isNotEmpty) {
        final activeTotalWeight =
            activeRemaining.fold<double>(0.0, (sum, c) => sum + c.weight);
        final activeMinSlotMl =
            (remainingDeficit / activeRemaining.length) < 150 ? 50 : 150;

        for (final s in activeRemaining) {
          final portion = remainingDeficit * (s.weight / activeTotalWeight);
          int rounded = (portion / 50).round() * 50;
          rounded = rounded.clamp(
            activeMinSlotMl,
            s.label == 'pre-sleep' ? 250 : 450,
          );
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

    int closestSlotId = -1;
    int minDiffMinutes = 999999;
    for (final c in candidates) {
      if (c.isBuffer ||
          slotMatches.containsKey(c.id) ||
          c.time.isBefore(pastCutoff)) {
        continue;
      }
      final diff = now.difference(c.time).inMinutes.abs();
      if (diff < minDiffMinutes) {
        minDiffMinutes = diff;
        closestSlotId = c.id;
      }
    }

    final result = <SmartHydrationSlot>[];
    for (final c in candidates) {
      if (c.isBuffer) {
        result.add(
          SmartHydrationSlot(
            id: c.id,
            label: c.label,
            time: c.time,
            scheduledTime: fmt.format(c.time),
            recommendedMl: 0,
            baselineMl: 0,
            isBuffer: true,
            bufferLabel: c.bufferLabel,
            note: c.note,
          ),
        );
      } else {
        final matched = slotMatches[c.id];
        final isLogged = matched != null;
        final isMissed = !isLogged && c.time.isBefore(pastCutoff);
        final base = baselineMl[c.id] ?? 250;
        final recommended = allocatedMl[c.id] ?? (isMissed ? 0 : base);
        final isCatchUp = c.isCatchUp ||
            (missedSlots.isNotEmpty && !isMissed && !isLogged && recommended > base);

        result.add(
          SmartHydrationSlot(
            id: c.id,
            label: c.label,
            time: c.time,
            scheduledTime: fmt.format(c.time),
            recommendedMl: recommended,
            baselineMl: base,
            isBuffer: false,
            isLogged: isLogged,
            matchedLog: matched,
            isCurrent: (c.id == closestSlotId) && !isLogged && !isMissed,
            isMissed: isMissed,
            isCatchUp: isCatchUp,
            note: isMissed
                ? 'missed schedule'
                : (isCatchUp ? '⚡ adaptive catch-up' : c.note),
          ),
        );
      }
    }
    return result;
  }

  /// Returns the next unlogged upcoming drinking slot from [referenceTime].
  SmartHydrationSlot? getNextUpcomingSlot(
    List<SmartHydrationSlot> slots, [
    DateTime? referenceTime,
  ]) {
    final now = referenceTime ?? DateTime.now();
    final pastCutoff = now.subtract(const Duration(minutes: 30));

    for (final s in slots) {
      if (!s.isBuffer &&
          !s.isLogged &&
          !s.isMissed &&
          !s.time.isBefore(pastCutoff)) {
        return s;
      }
    }
    return null;
  }

  void _rebalanceAllocations({
    required Map<int, int> allocations,
    required List<HydrationSlotCandidate> slots,
    required int targetTotal,
    required int maxNonPreSleepMl,
    required int minSlotMl,
  }) {
    if (slots.isEmpty) return;
    int currentSum = slots.fold<int>(0, (sum, s) => sum + (allocations[s.id] ?? 0));
    int delta = targetTotal - currentSum;
    if (delta == 0) return;

    final ordered = List<HydrationSlotCandidate>.from(slots)
      ..sort((a, b) {
        if (a.label == 'pre-sleep' && b.label != 'pre-sleep') return 1;
        if (b.label == 'pre-sleep' && a.label != 'pre-sleep') return -1;
        return b.weight.compareTo(a.weight);
      });

    int capFor(HydrationSlotCandidate slot, int nonPreSleepCap) =>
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
