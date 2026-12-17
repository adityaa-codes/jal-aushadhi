class Medicine {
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

  bool get isLowStock => currentStock <= refillThreshold;

  int? get estimatedDaysLeft {
    if (isAsNeeded) return null;
    if (currentStock <= 0) return 0;
    final days = scheduledWeekdays;
    if (days.isEmpty) return null;
    final freq = frequency.trim().toLowerCase();
    final dosesPerDay = (freq.contains('twice') || freq.contains('2x')) ? 2 : 1;
    final totalWeeklyDoses = days.length * dosesPerDay;
    return ((currentStock * 7) / totalWeeklyDoses).ceil();
  }

  String get estimatedSupplyLabel {
    final days = estimatedDaysLeft;
    return days != null ? '${days}d' : 'prn';
  }

  double get stockProgress => totalQuantity > 0 ? (currentStock / totalQuantity).clamp(0.0, 1.0) : 0.0;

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
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'] as String,
      name: map['name'] as String,
      dosage: map['dosage'] as String,
      unit: (map['unit'] as String?) ?? 'mg',
      format: (map['format'] as String?) ?? 'pill',
      scheduledTime: map['scheduledTime'] as String,
      foodTiming: (map['foodTiming'] as String?) ?? 'after food',
      frequency: (map['frequency'] as String?) ?? 'daily',
      currentStock: (map['currentStock'] as num?)?.toInt() ?? 0,
      refillThreshold: (map['refillThreshold'] as num?)?.toInt() ?? 7,
      totalQuantity: (map['totalQuantity'] as num?)?.toInt() ?? 30,
      isActive: (map['isActive'] as int? ?? 1) == 1,
      isCritical: (map['isCritical'] as int? ?? 0) == 1,
      instructions: (map['instructions'] as String?) ?? '',
      createdAt: (DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now()).toLocal(),
    );
  }
}
