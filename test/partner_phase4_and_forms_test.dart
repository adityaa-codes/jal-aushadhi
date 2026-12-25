import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jal_aushadhi/data/services/notifications/notification_constants.dart';
import 'package:jal_aushadhi/data/services/partner/partner_notification_dispatcher.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_alert.dart';
import 'package:jal_aushadhi/ui/core/theme/app_theme.dart';
import 'package:jal_aushadhi/ui/core/theme/app_typography.dart';
import 'package:jal_aushadhi/ui/features/partner/views/dialogs/partner_hydration_form_modal.dart';
import 'package:jal_aushadhi/ui/features/partner/views/dialogs/partner_medicine_form_modal.dart';

class _RecordingNotificationsPlugin extends Fake
    implements FlutterLocalNotificationsPlugin {
  int? lastId;
  String? lastTitle;
  String? lastBody;
  String? lastChannelId;
  NotificationVisibility? lastVisibility;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    lastId = id;
    lastTitle = title;
    lastBody = body;
    lastChannelId = notificationDetails?.android?.channelId;
    lastVisibility = notificationDetails?.android?.visibility;
  }
}

void main() {
  setUpAll(() {
    AppTypography.useGoogleFonts = false;
  });

  test('PartnerNotificationDispatcher routes channels and honors Q12 lock-screen redaction', () async {
    final plugin = _RecordingNotificationsPlugin();
    final dispatcher = PartnerNotificationDispatcher(plugin: plugin);
    const alert = PartnerAlert(
      id: 'alert-uuid-42',
      ownerUserId: 'mom-1',
      alertType: 'missed_dose_30m',
      title: 'Mom missed a critical dose',
      body: 'Metformin 500 mg is 30 min overdue.',
      redactedBody: 'Partner alert from Mom, tap to review.',
      createdAtMs: 0,
    );

    await dispatcher.showPartnerAlert(
      alert,
      receiverPriority: 'urgent',
      redactSensitiveContent: true,
    );
    expect(plugin.lastId, inInclusiveRange(800000000, 899999999));
    expect(plugin.lastChannelId, NotificationConstants.partnerMissedUrgentChannelId);
    expect(plugin.lastTitle, 'jal aushadhi partner alert');
    expect(plugin.lastBody, 'Partner alert from Mom, tap to review.');
    expect(plugin.lastBody, isNot(contains('Metformin')));
    expect(plugin.lastVisibility, NotificationVisibility.private);

    await dispatcher.showPartnerAlert(
      alert,
      receiverPriority: 'standard',
      redactSensitiveContent: false,
    );
    expect(plugin.lastChannelId, NotificationConstants.partnerMissedStandardChannelId);
    expect(plugin.lastBody, 'Metformin 500 mg is 30 min overdue.');
    expect(plugin.lastVisibility, NotificationVisibility.public);
  });

  testWidgets('Partner medicine & hydration form dialogs validate and return payloads',
      (WidgetTester tester) async {
    Map<String, dynamic>? medResult;
    Map<String, dynamic>? waterResult;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Column(
              children: [
                TextButton(
                  onPressed: () async {
                    medResult = await showPartnerMedicineFormDialog(
                      ctx,
                      ownerName: 'Mom',
                      isProposeMode: true,
                    );
                  },
                  child: const Text('open med'),
                ),
                TextButton(
                  onPressed: () async {
                    waterResult = await showPartnerHydrationFormDialog(
                      ctx,
                      ownerName: 'Mom',
                      isProposeMode: false,
                      existing: null,
                      fallbackTimezoneId: 'Asia/Kolkata',
                    );
                  },
                  child: const Text('open water'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open med'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'medicine name'), 'Metformin');
    await tester.enterText(find.widgetWithText(TextField, 'dosage'), '500');
    await tester.tap(find.text('propose'));
    await tester.pumpAndSettle();
    expect(medResult?['name'], 'Metformin');
    expect(medResult?['scheduledTime'], '08:00');

    await tester.tap(find.text('open water'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'custom daily target ml (optional)'),
      '2600',
    );
    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();
    expect(waterResult?['customTargetWaterMl'], 2600);
    expect(waterResult?['timezoneId'], 'Asia/Kolkata');
  });
}
