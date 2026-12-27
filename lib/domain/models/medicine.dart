import 'clock_time.dart';
import 'domain_bounds.dart';

class Medicine {
  static const List<String> formats = ['pill', 'capsule', 'drops', 'syrup'];
  static const String freqDaily = 'daily';
  static const String freqWeekdays = 'weekdays';
  static const String freqWeekends = 'weekends';
  static const String freqTwice = 'twice';
  static const String freqAsNeeded = 'as needed';
  static const String defaultOmittedDosage = '1';
  static const String defaultOmittedUnit = 'dose';

  final String id;
  final String name;
  final String dosage;
  final String unit;
  final String format; // pill, capsule, drops, syrup
  final String scheduledTime; // e.g. "08:30"
  final String foodTiming; // before food, with meal, after food, anytime
  final String frequency; // daily, weekdays, custom, as needed
  final int currentStock;
  final int refillThreshold;
  final int totalQuantity;
  final bool isActive;
  final bool isCritical;
  final String instructions;
  final int lastRefillSize;
  final String? mealAnchor;
  final DateTime createdAt;

  const Medicine({
    required this.id,
    required this.name,
    required this.dosage,
    this.unit = 'mg',
    this.format = 'pill',
    required this.scheduledTime,
    this.foodTiming = 'after food',
    this.frequency = 'daily',
    this.currentStock = 30,
    this.refillThreshold = 7,
    this.totalQuantity = 30,
    this.isActive = true,
    this.isCritical = false,
    this.instructions = '',
    this.lastRefillSize = 30,
    this.mealAnchor,
    required this.createdAt,
  });

  static const Map<String, int> _weekdayTokenMap = {
    'mon': DateTime.monday,
    'monday': DateTime.monday,
    'tue': DateTime.tuesday,
    'tues': DateTime.tuesday,
    'tuesday': DateTime.tuesday,
    'wed': DateTime.wednesday,
    'wednesday': DateTime.wednesday,
    'thu': DateTime.thursday,
    'thur': DateTime.thursday,
    'thurs': DateTime.thursday,
    'thursday': DateTime.thursday,
    'fri': DateTime.friday,
    'friday': DateTime.friday,
    'sat': DateTime.saturday,
    'saturday': DateTime.saturday,
    'sun': DateTime.sunday,
    'sunday': DateTime.sunday,
  };

  static const Set<int> _allWeekdays = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
    DateTime.saturday,
    DateTime.sunday,
  };

  static const Set<int> _workWeekdays = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  };

  bool get isAsNeeded {
    final freq = frequency.trim().toLowerCase();
    return freq.contains('as needed') || freq == 'prn';
  }

  /// Weekdays (1=Mon..7=Sun) this medicine is scheduled on; empty if as-needed.
  Set<int> get scheduledWeekdays {
    if (isAsNeeded) return const <int>{};
    final freq = frequency.trim().toLowerCase();
    if (freq == 'weekdays' || freq.contains('weekdays')) {
      return _workWeekdays;
    }
    if (freq == 'weekends' || freq.contains('weekends')) {
      return const {DateTime.saturday, DateTime.sunday};
    }
    final parsedDays = <int>{};
    for (final match in RegExp(r'[a-z]+').allMatches(freq)) {
      final day = _weekdayTokenMap[match.group(0)];
      if (day != null) parsedDays.add(day);
    }
    if (parsedDays.isNotEmpty) return parsedDays;
    return _allWeekdays;
  }

  bool isScheduledOn(DateTime date) {
    if (!isActive || isAsNeeded) return false;
    return scheduledWeekdays.contains(date.weekday);
  }

  /// Number of scheduled doses per active day (`0` for PRN, `2` for twice/2x, `1` otherwise).
  int get expectedDailyDoses {
    if (isAsNeeded) return 0;
    final freq = frequency.trim().toLowerCase();
    return (freq.contains('twice') || freq.contains('2x')) ? 2 : 1;
  }

  /// Active daily scheduled dose count (`0` when paused or PRN).
  int get dailyDoseCount => isActive ? expectedDailyDoses : 0;

  /// Scheduled wall-clock dose instants for [date] in chronological order.
  List<DateTime> scheduledSlotsOn(DateTime date) {
    if (isAsNeeded || !scheduledWeekdays.contains(date.weekday)) {
      return const [];
    }
    final clock = ClockTime.parse(scheduledTime);
    final primary = clock.onDate(date);
    if (expectedDailyDoses < 2) {
      return [primary];
    }
    final secondHour = (clock.hour + 12) % 24;
    final secondary = ClockTime(secondHour, clock.minute).onDate(date);
    final slots = [primary, secondary]..sort();
    return slots;
  }

  bool get isLowStock => currentStock <= refillThreshold;

  int? get estimatedDaysLeft {
    if (isAsNeeded) return null;
    if (currentStock <= 0) return 0;
    final days = scheduledWeekdays;
    if (days.isEmpty) return null;
    final totalWeeklyDoses = days.length * expectedDailyDoses;
    return ((currentStock * 7) / totalWeeklyDoses).ceil();
  }

  String get estimatedSupplyLabel {
    final days = estimatedDaysLeft;
    return days != null ? '${days}d' : 'prn';
  }

  /// True when an explicit dose/strength was provided instead of the omitted-dose placeholder.
  bool get hasExplicitDose =>
      !(dosage.trim() == defaultOmittedDosage &&
          unit.trim().toLowerCase() == defaultOmittedUnit);

  /// Short lowercase dose label, or empty string when dose was left optional.
  String get displayDose => hasExplicitDose ? '$dosage $unit' : '';

  /// Compact meal timing label with trailing `food` stripped for tight list rows.
  String get shortFoodTiming => foodTiming.toLowerCase().replaceAll(' food', '');

  double get stockProgress => totalQuantity > 0 ? (currentStock / totalQuantity).clamp(0.0, 1.0) : 0.0;

  int get effectiveRefillSize => lastRefillSize > 0 ? lastRefillSize : (totalQuantity > 0 ? totalQuantity : 30);

  Medicine copyWith({
    String? id,
    String? name,
    String? dosage,
    String? unit,
    String? format,
    String? scheduledTime,
    String? foodTiming,
    String? frequency,
    int? currentStock,
    int? refillThreshold,
    int? totalQuantity,
    bool? isActive,
    bool? isCritical,
    String? instructions,
    int? lastRefillSize,
    String? mealAnchor,
    bool clearMealAnchor = false,
    DateTime? createdAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      unit: unit ?? this.unit,
      format: format ?? this.format,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      foodTiming: foodTiming ?? this.foodTiming,
      frequency: frequency ?? this.frequency,
      currentStock: currentStock ?? this.currentStock,
      refillThreshold: refillThreshold ?? this.refillThreshold,
      totalQuantity: totalQuantity ?? this.totalQuantity,
      isActive: isActive ?? this.isActive,
      isCritical: isCritical ?? this.isCritical,
      instructions: instructions ?? this.instructions,
      lastRefillSize: lastRefillSize ?? this.lastRefillSize,
      mealAnchor: clearMealAnchor ? null : (mealAnchor ?? this.mealAnchor),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      'unit': unit,
      'format': format,
      'scheduledTime': scheduledTime,
      'foodTiming': foodTiming,
      'frequency': frequency,
      'currentStock': currentStock,
      'refillThreshold': refillThreshold,
      'totalQuantity': totalQuantity,
      'isActive': isActive ? 1 : 0,
      'isCritical': isCritical ? 1 : 0,
      'instructions': instructions,
      'lastRefillSize': lastRefillSize,
      'mealAnchor': mealAnchor,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    final rawTime = DomainBounds.requireNonEmptyString(
      map,
      'scheduledTime',
      entityName: 'Medicine',
    );
    final normalizedTime = ClockTime.parse(rawTime).format24h();
    final createdAtRaw = map['createdAt'] as String?;
    final parsedCreatedAt =
        (createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null) ??
            DateTime.now();

    return Medicine(
      id: DomainBounds.requireNonEmptyString(map, 'id', entityName: 'Medicine'),
      name: DomainBounds.requireNonEmptyString(map, 'name', entityName: 'Medicine'),
      dosage: DomainBounds.requireNonEmptyString(map, 'dosage', entityName: 'Medicine'),
      unit: (map['unit'] as String?) ?? 'mg',
      format: (map['format'] as String?) ?? 'pill',
      scheduledTime: normalizedTime,
      foodTiming: (map['foodTiming'] as String?) ?? 'after food',
      frequency: (map['frequency'] as String?) ?? 'daily',
      currentStock: ((map['currentStock'] as num?)?.toInt() ?? 0).clamp(
        DomainBounds.minStock,
        DomainBounds.maxStock,
      ),
      refillThreshold:
          ((map['refillThreshold'] as num?)?.toInt() ?? DomainBounds.defaultRefillThreshold).clamp(
        DomainBounds.minStock,
        DomainBounds.maxStock,
      ),
      totalQuantity:
          ((map['totalQuantity'] as num?)?.toInt() ?? DomainBounds.defaultTotalQuantity).clamp(
        DomainBounds.minStock,
        DomainBounds.maxStock,
      ),
      isActive: _parseFlag(map['isActive'], defaultValue: true),
      isCritical: _parseFlag(map['isCritical'], defaultValue: false),
      instructions: (map['instructions'] as String?) ?? '',
      lastRefillSize: ((map['lastRefillSize'] as num?)?.toInt() ??
              (map['totalQuantity'] as num?)?.toInt() ??
              DomainBounds.defaultTotalQuantity)
          .clamp(1, DomainBounds.maxStock),
      mealAnchor: (map['mealAnchor'] as String?)?.trim().isEmpty == true
          ? null
          : (map['mealAnchor'] as String?),
      createdAt: parsedCreatedAt.toLocal(),
    );
  }

  static bool _parseFlag(Object? raw, {required bool defaultValue}) {
    return switch (raw) {
      final bool b => b,
      final num n => n.toInt() == 1,
      _ => defaultValue,
    };
  }
}
