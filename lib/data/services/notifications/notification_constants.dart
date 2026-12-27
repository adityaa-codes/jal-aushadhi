import 'dart:typed_data';

/// Shared notification channel metadata and non-overlapping deterministic ID partitions.
class NotificationConstants {
  NotificationConstants._();

  static const String channelId = 'jal_aushadhi_alarms';
  static const String channelName = 'reminders';
  static const String channelDesc = 'medicine doses and water reminders';

  static const String silentChannelId = 'jal_aushadhi_alarms_silent';
  static const String silentChannelName = 'silent reminders';
  static const String silentChannelDesc = 'quiet visual reminders without sound';

  static const String criticalChannelId = 'jal_aushadhi_critical_alarms';
  static const String criticalChannelName = 'urgent medicine alarms';
  static const String criticalChannelDesc =
      'high-priority ongoing alarms for urgent medicines';

  static const String silentCriticalChannelId = 'jal_aushadhi_critical_alarms_silent';
  static const String silentCriticalChannelName = 'silent urgent medicine alarms';
  static const String silentCriticalChannelDesc =
      'quiet high-priority reminders for urgent medicines';

  static const String refillChannelId = 'jal_aushadhi_refill_channel';
  static const String refillChannelName = 'refill reminders';
  static const String refillChannelDesc = 'gentle reminders when stock runs low';

  static const String vaultChannelId = 'jal_aushadhi_vault_channel';
  static const String vaultChannelName = 'backups';
  static const String vaultChannelDesc = 'backup export and restore updates';

  // Dedicated opt-in Partner Mode notification channels (never reuse personal alarm channels).
  static const String partnerMissedUrgentChannelId = 'partner_missed_urgent';
  static const String partnerMissedUrgentChannelName = 'partner urgent missed doses';
  static const String partnerMissedUrgentChannelDesc =
      'high-priority missed urgent dose alerts for linked partners';

  static const String partnerMissedStandardChannelId = 'partner_missed_standard';
  static const String partnerMissedStandardChannelName = 'partner missed doses';
  static const String partnerMissedStandardChannelDesc =
      'standard missed dose updates for linked partners';

  static const String partnerWaterAlertsChannelId = 'partner_water_alerts';
  static const String partnerWaterAlertsChannelName = 'partner water updates';
  static const String partnerWaterAlertsChannelDesc =
      'hydration updates and check-ins for linked partners';

  static const String partnerUpdatesEditsChannelId = 'partner_updates_edits';
  static const String partnerUpdatesEditsChannelName = 'partner updates';
  static const String partnerUpdatesEditsChannelDesc =
      'routine suggestions, low stock, and gentle check-ins';

  static const int waterInactivityId = 195;
  static const int waterSnoozeId = 199;
  static const int vaultNotificationId = 9991;
  static const int followUpIntervalMinutes = 15;
  static const int followUpMaxCount = 2;

  static final Int64List standardVibrationPattern =
      Int64List.fromList([0, 500, 200, 500, 200, 800]);
  static final Int64List criticalVibrationPattern =
      Int64List.fromList([0, 800, 250, 800, 250, 1200]);

  /// Deterministic 31-bit FNV-1a hash so notification IDs remain stable across restarts.
  static int fnv1a32(String input) {
    const int fnvPrime = 0x01000193;
    int hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * fnvPrime) & 0xFFFFFFFF;
    }
    return hash & 0x7FFFFFFF;
  }

  /// Non-overlapping ID range: 50,000,000..449,999,999 (offsets 0..7 per medicine).
  static int medicineReminderId(String medId, {int weekdayOffset = 0}) =>
      50000000 + (fnv1a32(medId) % 50000000) * 8 + weekdayOffset.clamp(0, 7);

  /// Non-overlapping ID range: 500,000,000..599,999,999.
  static int medicineSnoozeId(String medId) =>
      500000000 + (fnv1a32(medId) % 100000000);

  /// Non-overlapping ID range: 600,000,000..689,999,999 (attempt 1..N per medicine).
  static int medicineFollowUpId(String medId, {int attempt = 1}) =>
      600000000 +
      (fnv1a32(medId) % 30000000) * 3 +
      attempt.clamp(1, followUpMaxCount);

  /// Non-overlapping ID range: 700,000,000..799,999,999.
  static int medicineLowStockId(String medId) =>
      700000000 + (fnv1a32(medId) % 100000000);

  /// Non-overlapping ID range: 800,000,000..899,999,999.
  static int partnerAlertId(String alertId) =>
      800000000 + (fnv1a32(alertId) % 100000000);
}
