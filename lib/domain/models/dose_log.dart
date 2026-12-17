class DoseLog {
  final String id;
  final String medicineId;
  final String medicineName;
  final String dosage;
  final String unit;
  final String action; // 'taken', 'snooze', 'skip'
  final DateTime timestamp;
  final String? notes;

  const DoseLog({
    required this.id,
    required this.medicineId,
    required this.medicineName,
    required this.dosage,
    required this.unit,
    required this.action,
    required this.timestamp,
    this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'medicineId': medicineId,
      'medicineName': medicineName,
      'dosage': dosage,
      'unit': unit,
      'action': action,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'timestampMs': timestamp.millisecondsSinceEpoch,
      'notes': notes,
    };
  }

  factory DoseLog.fromMap(Map<String, dynamic> map) {
    final rawMs = map['timestampMs'];
    final DateTime parsedTimestamp;
    if (rawMs is num && rawMs.toInt() != 0) {
      parsedTimestamp = DateTime.fromMillisecondsSinceEpoch(rawMs.toInt(), isUtc: true).toLocal();
    } else {
      parsedTimestamp = DateTime.parse(map['timestamp'] as String).toLocal();
    }
    return DoseLog(
      id: map['id'] as String,
      medicineId: map['medicineId'] as String,
      medicineName: map['medicineName'] as String,
      dosage: map['dosage'] as String,
      unit: map['unit'] as String,
      action: map['action'] as String,
      timestamp: parsedTimestamp,
      notes: map['notes'] as String?,
    );
  }
}
