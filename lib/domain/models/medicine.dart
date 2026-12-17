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

  bool get isLowStock => currentStock <= refillThreshold;

  int get estimatedDaysLeft {
    if (currentStock <= 0) return 0;
    if (frequency == 'daily') return currentStock;
    if (frequency.contains('weekdays')) return (currentStock * 7 / 5).ceil();
    return currentStock;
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
      'name': name.toLowerCase(),
      'dosage': dosage,
      'unit': unit.toLowerCase(),
      'format': format.toLowerCase(),
      'scheduledTime': scheduledTime,
      'foodTiming': foodTiming.toLowerCase(),
      'frequency': frequency.toLowerCase(),
      'currentStock': currentStock,
      'refillThreshold': refillThreshold,
      'totalQuantity': totalQuantity,
      'isActive': isActive ? 1 : 0,
      'isCritical': isCritical ? 1 : 0,
      'instructions': instructions,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Medicine.fromMap(Map<String, dynamic> map) {
    return Medicine(
      id: map['id'] as String,
      name: (map['name'] as String).toLowerCase(),
      dosage: map['dosage'] as String,
      unit: ((map['unit'] as String?) ?? 'mg').toLowerCase(),
      format: ((map['format'] as String?) ?? 'pill').toLowerCase(),
      scheduledTime: map['scheduledTime'] as String,
      foodTiming: ((map['foodTiming'] as String?) ?? 'after food').toLowerCase(),
      frequency: ((map['frequency'] as String?) ?? 'daily').toLowerCase(),
      currentStock: (map['currentStock'] as num?)?.toInt() ?? 0,
      refillThreshold: (map['refillThreshold'] as num?)?.toInt() ?? 7,
      totalQuantity: (map['totalQuantity'] as num?)?.toInt() ?? 30,
      isActive: (map['isActive'] as int? ?? 1) == 1,
      isCritical: (map['isCritical'] as int? ?? 0) == 1,
      instructions: (map['instructions'] as String?) ?? '',
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
