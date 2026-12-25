import 'dart:async';

/// Opaque push wakeup event carrying zero medication names or dosages.
class PartnerWakeupEvent {
  final String ownerUserId;
  final String alertId;
  final int rev;
  final String kind;

  const PartnerWakeupEvent({
    required this.ownerUserId,
    required this.alertId,
    required this.rev,
    required this.kind,
  });

  static PartnerWakeupEvent? tryParse(Map<String, dynamic> data) {
    if (data['type'] != 'jal_wakeup') return null;
    final ownerUserId = data['ownerUserId'] as String?;
    final alertId = data['alertId'] as String?;
    final rev = int.tryParse('${data['rev'] ?? ''}') ?? 0;
    final kind = data['kind'] as String?;
    if (ownerUserId == null || alertId == null || kind == null) return null;
    return PartnerWakeupEvent(
      ownerUserId: ownerUserId,
      alertId: alertId,
      rev: rev,
      kind: kind,
    );
  }
}

/// Vendor-neutral push transport interface (FCM on Android, noop in tests/offline).
abstract class PartnerPushTransport {
  Future<void> initialize();
  Future<String?> getToken();
  Stream<String> get onRegistrationChanged;
  Stream<PartnerWakeupEvent> get onWakeup;
  Future<void> dispose();
}

/// Offline no-op push transport used in tests, Offline Mode, and non-Android hosts.
class NoopPushTransport implements PartnerPushTransport {
  const NoopPushTransport();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> getToken() async => null;

  @override
  Stream<String> get onRegistrationChanged => const Stream<String>.empty();

  @override
  Stream<PartnerWakeupEvent> get onWakeup => const Stream<PartnerWakeupEvent>.empty();

  @override
  Future<void> dispose() async {}
}
