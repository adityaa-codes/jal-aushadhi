import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:jal_aushadhi/data/services/partner/auth_token_store.dart';
import 'package:jal_aushadhi/data/services/partner/partner_http_transport.dart';
import 'package:jal_aushadhi/data/services/partner/partner_notification_dispatcher.dart';
import 'package:jal_aushadhi/data/services/partner/partner_push_coordinator.dart';
import 'package:jal_aushadhi/data/services/partner/partner_push_transport.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_alert.dart';
import 'package:jal_aushadhi/domain/models/partner/partner_link.dart';
import 'package:jal_aushadhi/domain/models/partner/sync_state.dart';
import 'package:jal_aushadhi/domain/models/user_settings.dart';
import 'helpers/test_dependencies.dart';

class _FakePushTransport implements PartnerPushTransport {
  final StreamController<String> _regCtrl = StreamController<String>.broadcast();
  final StreamController<PartnerWakeupEvent> _wakeCtrl =
      StreamController<PartnerWakeupEvent>.broadcast();

  bool initialized = false;
  String? currentFid;

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<String?> getToken() async => currentFid;

  @override
  Stream<String> get onRegistrationChanged => _regCtrl.stream;

  @override
  Stream<PartnerWakeupEvent> get onWakeup => _wakeCtrl.stream;

  void emitFid(String fid) {
    currentFid = fid;
    _regCtrl.add(fid);
  }

  void emitWakeup(PartnerWakeupEvent event) => _wakeCtrl.add(event);

  @override
  Future<void> dispose() async {
    await _regCtrl.close();
    await _wakeCtrl.close();
  }
}

class _RecordingTransport implements PartnerHttpTransport {
  final List<({String method, String path, String? body})> requests = [];

  @override
  Future<PartnerHttpResponse> send({
    required String method,
    required Uri uri,
    Map<String, String> headers = const {},
    String? body,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    requests.add((method: method, path: uri.path, body: body));
    if (uri.path == '/v1/me' && method == 'PATCH') {
      return const PartnerHttpResponse(statusCode: 200, body: '{"user":{}}');
    }
    if (uri.path == '/v1/links') {
      return const PartnerHttpResponse(statusCode: 200, body: '{"links":[]}');
    }
    if (uri.path == '/v1/alerts') {
      return PartnerHttpResponse(
        statusCode: 200,
        body: json.encode({
          'alerts': [
            {
              'id': 'alert-1',
              'owner_user_id': 'owner-1',
              'alert_type': 'missed_dose_30m',
              'title': 'Mom missed Metformin',
              'body': 'Metformin 500mg overdue by 30m',
              'redacted_body': 'A scheduled medication is overdue',
              'created_at_ms': 1000,
            },
          ],
        }),
      );
    }
    return const PartnerHttpResponse(statusCode: 200, body: '{}');
  }
}

class _StubDispatcher implements PartnerNotificationDispatcher {
  final List<({PartnerAlert alert, String priority, bool redacted})> shown = [];

  @override
  Future<void> showPartnerAlert(
    PartnerAlert alert, {
    required String receiverPriority,
    required bool redactSensitiveContent,
  }) async {
    shown.add((alert: alert, priority: receiverPriority, redacted: redactSensitiveContent));
  }
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('offline mode never initializes push transport or sends FID', () async {
    final fakePush = _FakePushTransport()..currentFid = 'fid-offline';
    final http = _RecordingTransport();
    final dispatcher = _StubDispatcher();
    final deps = createScopedTestDependencies(
      partnerHttpTransport: http,
    );
    addTearDown(() => disposeScopedTestDependencies(deps));
    addTearDown(fakePush.dispose);

    final coordinator = PartnerPushCoordinator(
      dbService: deps.dbService,
      settingsRepo: deps.settingsRepo,
      apiClient: deps.partnerApiClient,
      syncEngine: deps.syncEngine,
      pushTransport: fakePush,
      notificationDispatcher: dispatcher,
    );
    addTearDown(coordinator.stop);

    await coordinator.startIfOnline();
    expect(fakePush.initialized, isFalse);
    expect(http.requests, isEmpty);
  });

  test('online mode uploads FID once, syncs wakeup, honors redaction and mute', () async {
    final fakePush = _FakePushTransport()..currentFid = 'fid-initial-123';
    final http = _RecordingTransport();
    final dispatcher = _StubDispatcher();
    final deps = createScopedTestDependencies(
      partnerHttpTransport: http,
    );
    await deps.authTokenStore.write(
      const AuthTokens(
        accessToken: 'tok',
        refreshToken: 'ref',
        expiresAtMs: 9999999999999,
        deviceId: 'dev-1',
      ),
    );
    addTearDown(() => disposeScopedTestDependencies(deps));
    addTearDown(fakePush.dispose);

    await deps.dbService.syncDao.saveSyncState(
      const SyncState(
        mode: 'online',
        userId: 'partner-1',
        email: 'p@example.com',
        deviceId: 'dev-1',
      ),
    );
    await deps.dbService.saveUserSettings(
      UserSettings(biometricLockEnabled: true),
    );
    await deps.dbService.partnerDao.upsertLinks([
      const PartnerLink(
        id: 'link-1',
        ownerUserId: 'owner-1',
        partnerUserId: 'partner-1',
        direction: 'incoming_partner',
        peerDisplayName: 'Mom',
        peerTimezoneId: 'Asia/Kolkata',
        status: 'active',
        receiverPriority: 'urgent',
        receiverMuted: false,
        updatedAtMs: 100,
      ),
    ]);

    final coordinator = PartnerPushCoordinator(
      dbService: deps.dbService,
      settingsRepo: deps.settingsRepo,
      apiClient: deps.partnerApiClient,
      syncEngine: deps.syncEngine,
      pushTransport: fakePush,
      notificationDispatcher: dispatcher,
    );
    addTearDown(coordinator.stop);

    await coordinator.startIfOnline();
    expect(fakePush.initialized, isTrue);
    expect(
      http.requests.where((r) => r.method == 'PATCH' && r.path == '/v1/me').length,
      1,
    );

    // Duplicate FID emission is ignored.
    fakePush.emitFid('fid-initial-123');
    await Future<void>.delayed(Duration.zero);
    expect(
      http.requests.where((r) => r.method == 'PATCH' && r.path == '/v1/me').length,
      1,
    );

    // Wakeup syncs alert and respects biometricLockEnabled redaction + urgent priority.
    await coordinator.handleWakeup(
      const PartnerWakeupEvent(
        ownerUserId: 'owner-1',
        alertId: 'alert-1',
        rev: 1,
        kind: 'missed_dose_30m',
      ),
    );
    expect(dispatcher.shown, hasLength(1));
    expect(dispatcher.shown.single.priority, 'urgent');
    expect(dispatcher.shown.single.redacted, isTrue);

    // Muted link suppresses notification display.
    await deps.dbService.partnerDao.upsertLinks([
      const PartnerLink(
        id: 'link-1',
        ownerUserId: 'owner-1',
        partnerUserId: 'partner-1',
        direction: 'incoming_partner',
        peerDisplayName: 'Mom',
        peerTimezoneId: 'Asia/Kolkata',
        status: 'active',
        receiverPriority: 'urgent',
        receiverMuted: true,
        updatedAtMs: 200,
      ),
    ]);
    await coordinator.handleWakeup(
      const PartnerWakeupEvent(
        ownerUserId: 'owner-1',
        alertId: 'alert-1',
        rev: 1,
        kind: 'missed_dose_30m',
      ),
    );
    expect(dispatcher.shown, hasLength(1));
  });
}
