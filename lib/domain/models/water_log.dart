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
      'timestamp': timestamp.toUtc().toIso8601String(),
      'timestampMs': timestamp.millisecondsSinceEpoch,
      'mealContext': mealContext,
    };
  }

  factory WaterLog.fromMap(Map<String, dynamic> map) {
    final rawMs = map['timestampMs'];
    final DateTime parsedTimestamp;
    if (rawMs is num && rawMs.toInt() != 0) {
      parsedTimestamp = DateTime.fromMillisecondsSinceEpoch(rawMs.toInt(), isUtc: true).toLocal();
    } else {
      parsedTimestamp = DateTime.parse(map['timestamp'] as String).toLocal();
    }
    return WaterLog(
      id: map['id'] as String,
      amountMl: (map['amountMl'] as num).toInt(),
      timestamp: parsedTimestamp,
      mealContext: (map['mealContext'] as String?) ?? 'interval',
    );
  }
}
