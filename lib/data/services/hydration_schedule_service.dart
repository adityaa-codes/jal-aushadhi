import '../../domain/models/user_settings.dart';
import '../../domain/models/water_log.dart';
import 'hydration/adaptive_rebalancer.dart';
import 'hydration/circadian_input_validator.dart';
import 'hydration/hydration_slot_generator.dart';
import 'hydration/meal_buffer_calculator.dart';
import 'hydration/smart_hydration_slot.dart';

export 'hydration/circadian_input_validator.dart';
export 'hydration/hydration_slot_generator.dart' show WaterSlotNotificationIds;
export 'hydration/smart_hydration_slot.dart';

/// Coordinated circadian hydration facade composing validation, buffers, slot generation, and adaptive rebalancing.
class HydrationScheduleService {
  static HydrationScheduleService instance = HydrationScheduleService();

  final CircadianInputValidator _validator;
  final MealBufferCalculator _bufferCalculator;
  final HydrationSlotGenerator _slotGenerator;
  final AdaptiveRebalancer _rebalancer;

  HydrationScheduleService({
    CircadianInputValidator validator = const CircadianInputValidator(),
    MealBufferCalculator bufferCalculator = const MealBufferCalculator(),
    HydrationSlotGenerator? slotGenerator,
    AdaptiveRebalancer? rebalancer,
  })  : _validator = validator,
        _bufferCalculator = bufferCalculator,
        _slotGenerator = slotGenerator ??
            HydrationSlotGenerator(bufferCalculator: bufferCalculator),
        _rebalancer =
            rebalancer ?? AdaptiveRebalancer(bufferCalculator: bufferCalculator);

  /// Resolves `"HH:mm"` on [date].
  DateTime parseTime(String hhmm, DateTime date) =>
      _bufferCalculator.parseTime(hhmm, date);

  /// Validates user-configured wake, meal, and sleep ordering explicitly without auto-shifting days.
  CircadianScheduleWindow validateCircadianOrder(
    UserSettings settings, {
    DateTime? referenceDate,
  }) =>
      _validator.resolve(settings, referenceDate ?? DateTime.now());

  /// Checks whether [dt] is inside any meal digestion pause window.
  bool isMealPause(DateTime dt, UserSettings settings) =>
      _bufferCalculator.isMealPause(dt, settings);

  /// Computes a chronologically sorted hydration schedule allocating 100% of [settings.effectiveDailyTargetMl].
  List<SmartHydrationSlot> generateSchedule({
    required UserSettings settings,
    List<WaterLog> todayLogs = const [],
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final window = _validator.resolve(settings, now);
    final baseCandidates = _slotGenerator.generateCandidates(
      settings: settings,
      window: window,
    );
    return _rebalancer.rebalance(
      settings: settings,
      baseCandidates: baseCandidates,
      todayLogs: todayLogs,
      now: now,
    );
  }

  /// Finds the next unlogged upcoming drinking slot from [referenceTime].
  SmartHydrationSlot? getNextUpcomingSlot(
    List<SmartHydrationSlot> slots, [
    DateTime? referenceTime,
  ]) =>
      _rebalancer.getNextUpcomingSlot(slots, referenceTime);
}
