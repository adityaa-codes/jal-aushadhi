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
      'medicineName': medicineName.toLowerCase(),
      'dosage': dosage,
      'unit': unit.toLowerCase(),
      'action': action.toLowerCase(),
      'timestamp': timestamp.toIso8601String(),
      'notes': notes?.toLowerCase(),
    };
  }

  factory DoseLog.fromMap(Map<String, dynamic> map) {
    return DoseLog(
      id: map['id'] as String,
      medicineId: map['medicineId'] as String,
      medicineName: (map['medicineName'] as String).toLowerCase(),
      dosage: map['dosage'] as String,
      unit: (map['unit'] as String).toLowerCase(),
      action: (map['action'] as String).toLowerCase(),
      timestamp: DateTime.parse(map['timestamp'] as String),
      notes: (map['notes'] as String?)?.toLowerCase(),
    );
  }
}
