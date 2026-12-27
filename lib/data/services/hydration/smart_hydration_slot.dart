import '../../../domain/models/water_log.dart';

/// Immutable hydration or digestion-buffer slot scheduled for a calendar day.
class SmartHydrationSlot {
  final int id;
  final String label;
  final DateTime time;
  final String scheduledTime;
  final int recommendedMl;
  final int baselineMl;
  final bool isBuffer;
  final String? bufferLabel;
  final bool isLogged;
  final WaterLog? matchedLog;
  final bool isCurrent;
  final bool isMissed;
  final bool isCatchUp;
  final String note;

  const SmartHydrationSlot({
    required this.id,
    required this.label,
    required this.time,
    required this.scheduledTime,
    required this.recommendedMl,
    this.baselineMl = 0,
    this.isBuffer = false,
    this.bufferLabel,
    this.isLogged = false,
    this.matchedLog,
    this.isCurrent = false,
    this.isMissed = false,
    this.isCatchUp = false,
    this.note = '',
  });

  /// Exact wall-clock instant on the scheduled calendar date (supports overnight pre-sleep).
  DateTime get scheduledAt => time;

  /// Short lowercase label for meal pause dividers without the verbose `digestion` prefix.
  String get shortBufferLabel =>
      (bufferLabel ?? label).toLowerCase().replaceAll(' digestion pause', ' pause');

  SmartHydrationSlot copyWith({
    bool? isLogged,
    WaterLog? matchedLog,
    bool? isCurrent,
    bool? isMissed,
    bool? isCatchUp,
    int? recommendedMl,
    int? baselineMl,
  }) {
    return SmartHydrationSlot(
      id: id,
      label: label,
      time: time,
      scheduledTime: scheduledTime,
      recommendedMl: recommendedMl ?? this.recommendedMl,
      baselineMl: baselineMl ?? this.baselineMl,
      isBuffer: isBuffer,
      bufferLabel: bufferLabel,
      isLogged: isLogged ?? this.isLogged,
      matchedLog: matchedLog ?? this.matchedLog,
      isCurrent: isCurrent ?? this.isCurrent,
      isMissed: isMissed ?? this.isMissed,
      isCatchUp: isCatchUp ?? this.isCatchUp,
      note: note,
    );
  }
}

/// Internal candidate slot before final intake allocation and log reconciliation.
class HydrationSlotCandidate {
  final int id;
  final String label;
  final DateTime time;
  final double weight;
  final bool isBuffer;
  final String? bufferLabel;
  final String note;
  final bool isCatchUp;

  const HydrationSlotCandidate({
    required this.id,
    required this.label,
    required this.time,
    this.weight = 1.0,
    this.isBuffer = false,
    this.bufferLabel,
    this.note = '',
    this.isCatchUp = false,
  });
}
