class WaterLog {
  final String id;
  final int amountMl;
  final DateTime timestamp;
  final String mealContext; // 'before breakfast', 'interval', 'custom', etc.

  const WaterLog({
    required this.id,
    required this.amountMl,
    required this.timestamp,
    this.mealContext = 'interval',
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amountMl': amountMl,
      'timestamp': timestamp.toIso8601String(),
      'mealContext': mealContext.toLowerCase(),
    };
  }

  factory WaterLog.fromMap(Map<String, dynamic> map) {
    return WaterLog(
      id: map['id'] as String,
      amountMl: (map['amountMl'] as num).toInt(),
      timestamp: DateTime.parse(map['timestamp'] as String),
      mealContext: ((map['mealContext'] as String?) ?? 'interval').toLowerCase(),
    );
  }
}
