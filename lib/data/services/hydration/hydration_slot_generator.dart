import '../../../domain/models/user_settings.dart';
import 'circadian_input_validator.dart';
import 'meal_buffer_calculator.dart';
import 'smart_hydration_slot.dart';

/// Notification ID ranges keeping recurring baseline water slots disjoint from today's catch-ups.
class WaterSlotNotificationIds {
  WaterSlotNotificationIds._();

  static const int baselineStartId = 101;
  static const int baselineEndId = 160;
  static const int catchUpStartId = 161;
  static const int catchUpEndId = 190;

  static const Map<String, int> _baselineLabelMap = {
    'wake-up': 101,
    'pre-breakfast': 102,
    'mid-morning': 103,
    'late-morning': 104,
    'pre-lunch': 105,
    'early-afternoon': 106,
    'mid-afternoon': 107,
    'late-afternoon': 108,
    'pre-dinner': 109,
    'evening': 110,
    'pre-sleep': 111,
  };

  /// Deterministic notification ID for recurring daily baseline water slots (101..160).
  static int baselineIdForLabel(String label) {
    final normalized = label.trim().toLowerCase();
    return _baselineLabelMap[normalized] ??
        (112 + (normalized.hashCode.abs() % (baselineEndId - 112 + 1)));
  }

  /// Non-colliding ID for a one-off today catch-up slot (161..190).
  static int catchUpIdAt(int index) =>
      (catchUpStartId + index).clamp(catchUpStartId, catchUpEndId);
}

/// Generates sorted daily hydration drinking and digestion-buffer candidate slots.
class HydrationSlotGenerator {
  final MealBufferCalculator _bufferCalculator;

  const HydrationSlotGenerator({
    MealBufferCalculator bufferCalculator = const MealBufferCalculator(),
  }) : _bufferCalculator = bufferCalculator;

  /// Generates daily candidates unconditionally sorted chronologically.
  List<HydrationSlotCandidate> generateCandidates({
    required UserSettings settings,
    required CircadianScheduleWindow window,
  }) {
    final pauseBeforeMin = settings.pauseBeforeMealMinutes;
    final pauseAfterMin = settings.pauseAfterMealMinutes;
    final preMealPrefix =
        pauseBeforeMin > 0 ? '${pauseBeforeMin}m pre-meal · ' : 'pre-meal · ';

    final candidates = <HydrationSlotCandidate>[];
    int nextBufferId = 2001;

    // 1. Wake-up kickstart: rehydrates cells after nocturnal dehydration.
    candidates.add(
      HydrationSlotCandidate(
        id: WaterSlotNotificationIds.baselineIdForLabel('wake-up'),
        label: 'wake-up',
        time: window.wake,
        weight: 1.35,
        note: 'morning kickstart · activate metabolism & rehydrate',
      ),
    );

    // 2. Pre-breakfast (only if >= 45 min after wake-up).
    final bfastBufferStart =
        window.breakfast.subtract(Duration(minutes: pauseBeforeMin));
    if (bfastBufferStart.difference(window.wake).inMinutes >= 45) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('pre-breakfast'),
          label: 'pre-breakfast',
          time: bfastBufferStart,
          weight: 1.0,
          note: '${preMealPrefix}prepares stomach enzymes',
        ),
      );
    }

    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(
        HydrationSlotCandidate(
          id: nextBufferId++,
          label: 'digestion pause',
          time: window.breakfast,
          isBuffer: true,
          bufferLabel: _bufferCalculator.formatPauseLabel(
            window.breakfast,
            'breakfast',
            pauseBeforeMinutes: pauseBeforeMin,
            pauseAfterMinutes: pauseAfterMin,
          ),
        ),
      );
    }

    // 3. Morning intervals between breakfast buffer end and lunch buffer start.
    final bfastBufferEnd =
        window.breakfast.add(Duration(minutes: pauseAfterMin));
    final lunchBufferStart =
        window.lunch.subtract(Duration(minutes: pauseBeforeMin));
    final morningSpanMin = lunchBufferStart.difference(bfastBufferEnd).inMinutes;

    if (morningSpanMin >= 180) {
      final step = morningSpanMin ~/ 3;
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('mid-morning'),
          label: 'mid-morning',
          time: bfastBufferEnd.add(Duration(minutes: step)),
          weight: 1.0,
          note: 'mid-morning cellular hydration',
        ),
      );
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('late-morning'),
          label: 'late-morning',
          time: bfastBufferEnd.add(Duration(minutes: step * 2)),
          weight: 1.0,
          note: 'sustained energy & focus boost',
        ),
      );
    } else if (morningSpanMin >= 60) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('mid-morning'),
          label: 'mid-morning',
          time: bfastBufferEnd.add(Duration(minutes: morningSpanMin ~/ 2)),
          weight: 1.0,
          note: 'mid-morning cellular hydration',
        ),
      );
    }

    if (!lunchBufferStart.isBefore(bfastBufferEnd)) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('pre-lunch'),
          label: 'pre-lunch',
          time: lunchBufferStart,
          weight: 1.15,
          note: '${preMealPrefix}supports satiety & digestion',
        ),
      );
    }

    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(
        HydrationSlotCandidate(
          id: nextBufferId++,
          label: 'digestion pause',
          time: window.lunch,
          isBuffer: true,
          bufferLabel: _bufferCalculator.formatPauseLabel(
            window.lunch,
            'lunch',
            pauseBeforeMinutes: pauseBeforeMin,
            pauseAfterMinutes: pauseAfterMin,
          ),
        ),
      );
    }

    // 4. Afternoon intervals between lunch buffer end and dinner buffer start.
    final lunchBufferEnd = window.lunch.add(Duration(minutes: pauseAfterMin));
    final dinnerBufferStart =
        window.dinner.subtract(Duration(minutes: pauseBeforeMin));
    final afternoonSpanMin =
        dinnerBufferStart.difference(lunchBufferEnd).inMinutes;

    if (afternoonSpanMin >= 300) {
      final step = afternoonSpanMin ~/ 4;
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('early-afternoon'),
          label: 'early-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: step)),
          weight: 1.0,
          note: 'post-lunch mental alert & hydration',
        ),
      );
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('mid-afternoon'),
          label: 'mid-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: step * 2)),
          weight: 1.0,
          note: 'combats afternoon fatigue',
        ),
      );
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('late-afternoon'),
          label: 'late-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: step * 3)),
          weight: 1.0,
          note: 'end-of-workday rehydration',
        ),
      );
    } else if (afternoonSpanMin >= 180) {
      final step = afternoonSpanMin ~/ 3;
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('early-afternoon'),
          label: 'early-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: step)),
          weight: 1.0,
          note: 'early afternoon hydration',
        ),
      );
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('late-afternoon'),
          label: 'late-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: step * 2)),
          weight: 1.0,
          note: 'late afternoon hydration',
        ),
      );
    } else if (afternoonSpanMin >= 60) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('mid-afternoon'),
          label: 'mid-afternoon',
          time: lunchBufferEnd.add(Duration(minutes: afternoonSpanMin ~/ 2)),
          weight: 1.0,
          note: 'afternoon steady hydration',
        ),
      );
    }

    if (!dinnerBufferStart.isBefore(lunchBufferEnd)) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('pre-dinner'),
          label: 'pre-dinner',
          time: dinnerBufferStart,
          weight: 1.15,
          note: '${preMealPrefix}supports digestive lining',
        ),
      );
    }

    if (pauseBeforeMin > 0 || pauseAfterMin > 0) {
      candidates.add(
        HydrationSlotCandidate(
          id: nextBufferId++,
          label: 'digestion pause',
          time: window.dinner,
          isBuffer: true,
          bufferLabel: _bufferCalculator.formatPauseLabel(
            window.dinner,
            'dinner',
            pauseBeforeMinutes: pauseBeforeMin,
            pauseAfterMinutes: pauseAfterMin,
          ),
        ),
      );
    }

    // 5. Evening and 60m pre-sleep taper.
    final dinnerBufferEnd = window.dinner.add(Duration(minutes: pauseAfterMin));
    final preSleepTime = window.sleep.subtract(const Duration(minutes: 60));
    final eveningSpanMin = preSleepTime.difference(dinnerBufferEnd).inMinutes;

    if (eveningSpanMin >= 75) {
      candidates.add(
        HydrationSlotCandidate(
          id: WaterSlotNotificationIds.baselineIdForLabel('evening'),
          label: 'evening',
          time: dinnerBufferEnd.add(Duration(minutes: eveningSpanMin ~/ 2)),
          weight: 0.85,
          note: 'gentle evening fluid intake',
        ),
      );
    }

    candidates.add(
      HydrationSlotCandidate(
        id: WaterSlotNotificationIds.baselineIdForLabel('pre-sleep'),
        label: 'pre-sleep',
        time: preSleepTime,
        weight: 0.65,
        note: '60m pre-sleep taper · avoids night-waking',
      ),
    );

    // Guarantee chronological ordering regardless of custom anchor times or catch-ups.
    candidates.sort((a, b) => a.time.compareTo(b.time));
    return candidates;
  }
}
