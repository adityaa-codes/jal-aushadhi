import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../domain/models/partner/partner_alert.dart';
import '../notifications/notification_constants.dart';

/// Displays partner notifications on dedicated channels and disjoint 800M..899M IDs.
///
/// Honors Q12 lock-screen privacy: hides medication names/dosages behind
/// [PartnerAlert.redactedBody] whenever [redactSensitiveContent] is true.
class PartnerNotificationDispatcher {
  PartnerNotificationDispatcher({required FlutterLocalNotificationsPlugin plugin})
      : _plugin = plugin;

  final FlutterLocalNotificationsPlugin _plugin;

  static ({String id, String name, String desc, Importance importance, Priority priority})
      channelForAlert({
    required String alertType,
    required String receiverPriority,
  }) {
    if (alertType.startsWith('missed_dose')) {
      if (receiverPriority == 'urgent') {
        return (
          id: NotificationConstants.partnerMissedUrgentChannelId,
          name: NotificationConstants.partnerMissedUrgentChannelName,
          desc: NotificationConstants.partnerMissedUrgentChannelDesc,
          importance: Importance.max,
          priority: Priority.max,
        );
      }
      return (
        id: NotificationConstants.partnerMissedStandardChannelId,
        name: NotificationConstants.partnerMissedStandardChannelName,
        desc: NotificationConstants.partnerMissedStandardChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      );
    }
    if (alertType == 'hydration_deficit') {
      return (
        id: NotificationConstants.partnerWaterAlertsChannelId,
        name: NotificationConstants.partnerWaterAlertsChannelName,
        desc: NotificationConstants.partnerWaterAlertsChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
    }
    return (
      id: NotificationConstants.partnerUpdatesEditsChannelId,
      name: NotificationConstants.partnerUpdatesEditsChannelName,
      desc: NotificationConstants.partnerUpdatesEditsChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
    );
  }

  Future<void> showPartnerAlert(
    PartnerAlert alert, {
    required String receiverPriority,
    required bool redactSensitiveContent,
  }) async {
    final ch = channelForAlert(
      alertType: alert.alertType,
      receiverPriority: receiverPriority,
    );
    final visibleTitle = redactSensitiveContent ? 'jal aushadhi partner alert' : alert.title;
    final visibleBody = redactSensitiveContent ? alert.redactedBody : alert.body;

    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        ch.id,
        ch.name,
        channelDescription: ch.desc,
        importance: ch.importance,
        priority: ch.priority,
        visibility: redactSensitiveContent
            ? NotificationVisibility.private
            : NotificationVisibility.public,
      ),
    );

    await _plugin.show(
      id: NotificationConstants.partnerAlertId(alert.id),
      title: visibleTitle,
      body: visibleBody,
      notificationDetails: details,
      payload: 'partner_alert:${alert.ownerUserId}:${alert.id}',
    );
  }
}
