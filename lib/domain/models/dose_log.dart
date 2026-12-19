import 'domain_bounds.dart';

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
    final parsedTimestamp = switch ((map['timestampMs'], map['timestamp'])) {
      (final num ms, _) when ms.isFinite && ms.toInt() > 0 =>
        DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true).toLocal(),
      (_, final String rawTs) when DateTime.tryParse(rawTs) != null =>
        DateTime.parse(rawTs).toLocal(),
      _ => throw const FormatException('DoseLog missing valid timestamp'),
    };
    final action = DomainBounds.requireNonEmptyString(
      map,
      'action',
      entityName: 'DoseLog',
    ).toLowerCase();
    if (!DomainBounds.validDoseActions.contains(action)) {
      throw FormatException('DoseLog.action has unsupported value: $action');
    }

    return DoseLog(
      id: DomainBounds.requireNonEmptyString(map, 'id', entityName: 'DoseLog'),
      medicineId: DomainBounds.requireNonEmptyString(map, 'medicineId', entityName: 'DoseLog'),
      medicineName: DomainBounds.requireNonEmptyString(map, 'medicineName', entityName: 'DoseLog'),
      dosage: DomainBounds.requireNonEmptyString(map, 'dosage', entityName: 'DoseLog'),
      unit: DomainBounds.requireNonEmptyString(map, 'unit', entityName: 'DoseLog'),
      action: action,
      timestamp: parsedTimestamp,
      notes: map['notes'] as String?,
    );
  }
}
