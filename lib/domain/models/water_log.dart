import 'domain_bounds.dart';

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
    final parsedTimestamp = switch ((map['timestampMs'], map['timestamp'])) {
      (final num ms, _) when ms.isFinite && ms.toInt() > 0 =>
        DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true).toLocal(),
      (_, final String rawTs) when DateTime.tryParse(rawTs) != null =>
        DateTime.parse(rawTs).toLocal(),
      _ => throw const FormatException('WaterLog missing valid timestamp'),
    };
    final rawAmount = DomainBounds.requireInt(
      map,
      'amountMl',
      entityName: 'WaterLog',
    );
    return WaterLog(
      id: DomainBounds.requireNonEmptyString(map, 'id', entityName: 'WaterLog'),
      amountMl: rawAmount.clamp(
        DomainBounds.minWaterLogMl,
        DomainBounds.maxWaterLogMl,
      ),
      timestamp: parsedTimestamp,
      mealContext: (map['mealContext'] as String?) ?? 'interval',
    );
  }
}
